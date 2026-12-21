/* A file browser for the files in a repository or file group, built on Table.
 *
 * Files are given as a flat list of entries whose keys are paths, e.g. "src/main.py". Folders are
 * the keys ending with "/", plus the folders that hold the other keys.
 */
import React from "react";
import {createColumnHelper} from "@tanstack/react-table";
import {FontAwesomeIcon} from "@fortawesome/react-fontawesome";

import Table from "./table/table";

const columnHelper = createColumnHelper();

const DRAFT_FOLDER_NAME = "__new__";
const IMAGE_EXTENSIONS = ["jpg", "jpeg", "png", "bmp"];
const collator = new Intl.Collator(undefined, {numeric: true, sensitivity: "base"});

const isFolderKey = key => key.endsWith("/");

// The key of the folder that holds key, e.g. "a/" for "a/b.txt" and "a/b/", and "" for "b.txt"
export const parentFolderKey = key => {
  const path = isFolderKey(key) ? key.slice(0, -1) : key;
  return path.substring(0, path.lastIndexOf("/") + 1);
};

const nameFromKey = key => {
  const path = isFolderKey(key) ? key.slice(0, -1) : key;
  return path.substring(path.lastIndexOf("/") + 1);
};

// The folder that files would be added to with this item selected: the item itself if it is a
// folder, otherwise the folder that holds it
const folderTarget = item => {
  if (!item) {
    return null;
  }
  return item.isFolder ? item.key : parentFolderKey(item.key);
};

// Folders first, then files, each in natural order by name. A new folder being named goes last.
const compareItems = (a, b) => {
  if (a.isFolder !== b.isFolder) {
    return a.isFolder ? -1 : 1;
  }
  if (a.isDraft !== b.isDraft) {
    return a.isDraft ? 1 : -1;
  }
  return collator.compare(a.name, b.name);
};

const makeItem = (entry, key) => ({
  ...entry,
  key,
  relativeKey: key,
  name: nameFromKey(key),
  isFolder: isFolderKey(key),
});

// Builds the tree of rows shown by the browser, and a map from each row's key to its row
export function buildFileTree(files, {draftFolderKey = null, deletingKey = null} = {}) {
  const root = {subRows: []};
  const itemsByKey = new Map();

  const getFolder = key => {
    if (key === "") {
      return root;
    }
    if (!itemsByKey.has(key)) {
      const folder = {...makeItem({}, key), subRows: []};
      itemsByKey.set(key, folder);
      getFolder(parentFolderKey(key)).subRows.push(folder);
    }
    return itemsByKey.get(key);
  };

  files.forEach(entry => {
    if (isFolderKey(entry.key)) {
      Object.assign(getFolder(entry.key), entry);
    } else {
      const item = makeItem(entry, entry.key);
      itemsByKey.set(item.key, item);
      getFolder(parentFolderKey(item.key)).subRows.push(item);
    }
  });

  if (draftFolderKey !== null) {
    getFolder(parentFolderKey(draftFolderKey)).subRows.push({
      ...makeItem({}, draftFolderKey),
      isDraft: true,
    });
  }
  if (deletingKey !== null && itemsByKey.has(deletingKey)) {
    itemsByKey.get(deletingKey).isDeleting = true;
  }

  const sortItems = items => {
    items.sort(compareItems);
    items.forEach(item => item.subRows && sortItems(item.subRows));
    return items;
  };
  return {rows: sortItems(root.subRows), itemsByKey};
}

function fileIcon(name) {
  const extension = name.substring(name.lastIndexOf(".") + 1).toLowerCase();
  if (IMAGE_EXTENSIONS.includes(extension)) {
    return <FontAwesomeIcon icon="fa-solid fa-file-image" />;
  } else if (extension === "pdf") {
    return <FontAwesomeIcon icon="fa-solid fa-file-pdf" />;
  } else {
    return <FontAwesomeIcon icon="fa-solid fa-file" />;
  }
}

function folderIcon(isOpen) {
  return <FontAwesomeIcon icon={isOpen ? "fa-solid fa-folder-open" : "fa-solid fa-folder"} />;
}

function NewFolderForm({onSubmit, onCancel}) {
  const [name, setName] = React.useState(I18n.t("submissions.repo_browser.new_folder"));
  const inputRef = React.useRef(null);

  // Selects the default name, so that typing replaces it
  React.useEffect(() => inputRef.current?.select(), []);

  return (
    <form
      className="renaming"
      onSubmit={event => {
        event.preventDefault();
        onSubmit(name);
      }}
    >
      {folderIcon(false)}
      <input
        ref={inputRef}
        type="text"
        aria-label={I18n.t("submissions.repo_browser.folder_name")}
        value={name}
        onChange={event => setName(event.target.value)}
        onBlur={onCancel}
        onKeyDown={event => event.key === "Escape" && onCancel()}
        autoFocus
      />
    </form>
  );
}

function DeleteConfirmation({item, onSubmit, onCancel}) {
  return (
    <form
      className="deleting"
      onSubmit={event => {
        event.preventDefault();
        onSubmit(item);
      }}
      onKeyDown={event => event.key === "Escape" && onCancel()}
    >
      {item.isFolder ? (
        <span>
          {folderIcon(false)}
          {item.name}
        </span>
      ) : (
        <a href={item.url || "#"} download="download" onClick={event => event.preventDefault()}>
          <FontAwesomeIcon icon="fa-solid fa-download" className="file-download" />
          {item.name}
        </a>
      )}
      <span>
        <button type="submit" autoFocus>
          <FontAwesomeIcon icon="fa-solid fa-trash" />
          {I18n.t("submissions.repo_browser.confirm_deletion")}
        </button>
      </span>
    </form>
  );
}

function NameCell({item, depth, isExpanded, actions}) {
  let content;
  if (item.isDraft) {
    content = (
      <NewFolderForm
        onSubmit={name => actions.current.submitNewFolder(name)}
        onCancel={() => actions.current.cancelAction()}
      />
    );
  } else if (item.isDeleting) {
    content = (
      <DeleteConfirmation
        item={item}
        onSubmit={selected => actions.current.submitDelete(selected)}
        onCancel={() => actions.current.cancelAction()}
      />
    );
  } else if (item.isFolder) {
    content = (
      <button
        type="button"
        className="file-browser-name folder-name"
        aria-expanded={isExpanded}
        onClick={() => actions.current.toggleFolder(item.key)}
      >
        {folderIcon(isExpanded)}
        {item.name}
      </button>
    );
  } else {
    content = (
      <>
        {fileIcon(item.name)}
        <button type="button" className="file-browser-name">
          {item.name}
        </button>
        <a
          href={item.url || "#"}
          download={item.name}
          title={I18n.t("download_the", {item: item.name})}
        >
          <FontAwesomeIcon icon="fa-solid fa-download" className="file-download" />
        </a>
      </>
    );
  }

  return (
    <div data-file-key={item.key} style={{paddingLeft: depth * 16 + "px"}}>
      {content}
    </div>
  );
}

export default function FileManager({
  files,
  noFilesMessage,
  readOnly = false,
  disableActions = {},
  downloadAllURL,
  enableUrlSubmit = false,
  isSubmittingItems = false,
  onActionBarAddFileClick,
  onActionBarSubmitURLClick,
  onCreateFiles,
  onCreateFolder,
  onDeleteFile,
  onDeleteFolder,
  onSelectFile,
}) {
  const [selectedKey, setSelectedKey] = React.useState(null);
  const [expanded, setExpanded] = React.useState({});
  // The folder that a new folder is being named in, or null when no folder is being added
  const [newFolderParent, setNewFolderParent] = React.useState(null);
  const [deletingKey, setDeletingKey] = React.useState(null);
  // The key of the row that files are being dragged over, "" over the header, or null
  const [dragOverKey, setDragOverKey] = React.useState(null);
  const browserRef = React.useRef(null);

  const draftFolderKey =
    newFolderParent === null ? null : `${newFolderParent}${DRAFT_FOLDER_NAME}/`;
  const {rows, itemsByKey} = React.useMemo(
    () => buildFileTree(files, {draftFolderKey, deletingKey}),
    [files, draftFolderKey, deletingKey]
  );
  const selectedItem = itemsByKey.get(selectedKey) ?? null;

  const cancelAction = () => {
    setNewFolderParent(null);
    setDeletingKey(null);
  };

  // Actions used by the cells, which are rendered once per row and read the latest actions here
  const actions = React.useRef(null);
  actions.current = {
    cancelAction,
    select: item => {
      if (item.isDraft) {
        return;
      }
      if (item.key !== deletingKey) {
        setDeletingKey(null);
      }
      setSelectedKey(item.key);
      if (!item.isFolder) {
        onSelectFile?.(item);
      }
    },
    toggleFolder: key =>
      setExpanded(old => {
        const {[key]: isExpanded, ...rest} = old;
        return isExpanded ? rest : {...old, [key]: true};
      }),
    submitNewFolder: name => {
      const trimmed = name.trim();
      if (!trimmed || trimmed.includes("/") || trimmed.includes("\\")) {
        return;
      }
      const key = `${newFolderParent}${trimmed}/`;
      setNewFolderParent(null);
      setSelectedKey(key);
      onCreateFolder(key);
    },
    submitDelete: item => {
      setDeletingKey(null);
      setSelectedKey(null);
      if (item.isFolder) {
        onDeleteFolder([item.key]);
      } else {
        onDeleteFile([item.key]);
      }
    },
  };

  // Clears the selection when the user clicks outside the browser
  React.useEffect(() => {
    const handleClick = event => {
      if (browserRef.current && !browserRef.current.contains(event.target)) {
        setSelectedKey(null);
        actions.current.cancelAction();
      }
    };
    window.addEventListener("click", handleClick);
    return () => window.removeEventListener("click", handleClick);
  }, []);

  const handleRowClick = React.useCallback(row => actions.current.select(row.original), []);

  const getRowClassName = React.useCallback(
    row =>
      [
        row.original.isFolder ? "folder" : "file",
        row.original.key === selectedKey ? "selected" : "",
        row.original.key === dragOverKey ? "dragover" : "",
      ]
        .filter(Boolean)
        .join(" "),
    [selectedKey, dragOverKey]
  );

  const columns = React.useMemo(
    () => [
      columnHelper.display({
        id: "name",
        header: () => I18n.t("attributes.filename"),
        size: 300,
        enableResizing: false,
        meta: {className: "name", headerClassName: "name", rowheader: true},
        cell: ({row}) => (
          <NameCell
            item={row.original}
            depth={row.depth}
            isExpanded={row.getIsExpanded()}
            actions={actions}
          />
        ),
      }),
      columnHelper.display({
        id: "submitted_date",
        header: () => I18n.t("submissions.repo_browser.submitted_at"),
        size: 280,
        enableResizing: false,
        meta: {className: "modified", headerClassName: "modified"},
        cell: ({row}) => (row.original.isFolder ? null : (row.original.submitted_date ?? "-")),
      }),
      columnHelper.display({
        id: "revision_by",
        header: () => I18n.t("submissions.repo_browser.revised_by"),
        size: 160,
        enableResizing: false,
        meta: {className: "modified", headerClassName: "modified"},
        cell: ({row}) => row.original.revision_by,
      }),
    ],
    []
  );

  // Files dragged from the user's computer are added to the folder they are dropped on, or to
  // the folder holding the file they are dropped on. Dropped anywhere else, they are added to the
  // top folder.
  const canDropFiles = !readOnly && typeof onCreateFiles === "function";

  const dropTargetKey = event => {
    const rowElement = event.target.closest?.(".rt-tbody .rt-tr");
    return rowElement?.querySelector("[data-file-key]")?.dataset.fileKey ?? "";
  };

  const handleDragOver = event => {
    if (!canDropFiles || !Array.from(event.dataTransfer.types).includes("Files")) {
      return;
    }
    event.preventDefault();
    event.dataTransfer.dropEffect = "copy";
    const key = dropTargetKey(event);
    if (key !== dragOverKey) {
      setDragOverKey(key);
    }
  };

  const handleDragLeave = event => {
    if (!event.currentTarget.contains(event.relatedTarget)) {
      setDragOverKey(null);
    }
  };

  const handleDrop = event => {
    if (!canDropFiles) {
      return;
    }
    event.preventDefault();
    setDragOverKey(null);
    const droppedFiles = Array.from(event.dataTransfer.files);
    if (!droppedFiles.length) {
      return;
    }
    const key = dropTargetKey(event);
    const item = itemsByKey.get(key);
    const folder = item ? folderTarget(item) : key && parentFolderKey(key);
    setSelectedKey(null);
    if (folder) {
      setExpanded(old => ({...old, [folder]: true}));
    }
    onCreateFiles(droppedFiles, folder);
  };

  const handleAddFileClick = event => {
    event.preventDefault();
    onActionBarAddFileClick(folderTarget(selectedItem));
  };

  const handleSubmitURLClick = event => {
    event.preventDefault();
    onActionBarSubmitURLClick(folderTarget(selectedItem));
  };

  const handleAddFolderClick = event => {
    event.preventDefault();
    if (newFolderParent !== null) {
      return;
    }
    const parent = folderTarget(selectedItem) ?? "";
    setDeletingKey(null);
    setSelectedKey(parent || null);
    if (parent) {
      setExpanded(old => ({...old, [parent]: true}));
    }
    setNewFolderParent(parent);
  };

  const handleDeleteClick = event => {
    event.preventDefault();
    setNewFolderParent(null);
    setDeletingKey(selectedKey);
  };

  const renderActionBar = () => {
    const actionLink = (key, icon, text, onClick) => (
      <li key={key}>
        <a onClick={onClick} href="#" role="button">
          <FontAwesomeIcon icon={icon} />
          {text}
        </a>
      </li>
    );

    const actionItems = [];
    if (downloadAllURL && !disableActions.downloadAll) {
      actionItems.push(
        <li key="action-download-all">
          <a href={downloadAllURL} role="button">
            <FontAwesomeIcon icon="fa-solid fa-download" />
            {I18n.t("download_the", {item: I18n.t("all")})}
          </a>
        </li>
      );
    }

    if (!readOnly) {
      const uploadLocale = isSubmittingItems ? "submit_the" : "upload_the";
      actionItems.push(
        actionLink(
          "action-add-file",
          "fa-solid fa-upload",
          I18n.t(uploadLocale, {item: I18n.t("file")}),
          handleAddFileClick
        )
      );
      if (enableUrlSubmit) {
        actionItems.push(
          actionLink(
            "action-add-link",
            "fa-solid fa-link",
            I18n.t("submit_the", {item: I18n.t("submissions.student.link")}),
            handleSubmitURLClick
          )
        );
      }
      if (!disableActions.addFolder && typeof onCreateFolder === "function") {
        actionItems.push(
          actionLink(
            "action-add-folder",
            "fa-solid fa-folder-plus",
            I18n.t("add_folder"),
            handleAddFolderClick
          )
        );
      }

      const canDeleteSelection =
        selectedItem &&
        (selectedItem.isFolder
          ? typeof onDeleteFolder === "function" && !disableActions.deleteFolder
          : typeof onDeleteFile === "function" && !disableActions.deleteFile);
      if (canDeleteSelection) {
        actionItems.push(
          actionLink("action-delete", "fa-solid fa-trash", I18n.t("delete"), handleDeleteClick)
        );
      } else if (!selectedItem) {
        actionItems.push(
          <li key="action-delete" className="disabled">
            <FontAwesomeIcon icon="fa-solid fa-trash" />
            {I18n.t("delete")}
          </li>
        );
      }
    }

    return (
      <div className="action-bar">
        {actionItems.length ? (
          <ul className="item-actions">{actionItems}</ul>
        ) : (
          <div className="item-actions">&nbsp;</div>
        )}
      </div>
    );
  };

  return (
    <div className="file-browser" ref={browserRef}>
      {renderActionBar()}
      <div
        className={`files${dragOverKey === "" ? " -dragover" : ""}`}
        onDragOver={handleDragOver}
        onDragLeave={handleDragLeave}
        onDrop={handleDrop}
      >
        <Table
          columns={columns}
          data={rows}
          label={I18n.t("submissions.repo_browser.files")}
          noDataText={noFilesMessage}
          getRowId={row => row.key}
          getSubRows={row => row.subRows}
          getRowClassName={getRowClassName}
          onRowClick={handleRowClick}
          expanded={expanded}
          onExpandedChange={setExpanded}
        />
      </div>
    </div>
  );
}
