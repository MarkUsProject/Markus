/* A file manager for the files in a repository or file group: a Table of files and folders with an
 * action bar above it. See file_tree.js for how the files are given.
 */
import React from "react";
import {createColumnHelper} from "@tanstack/react-table";

import Table from "../table/table";
import ActionBar from "./action_bar";
import NameCell from "./name_cell";
import {buildFileTree, folderTarget, parentFolderKey} from "./file_tree";

const columnHelper = createColumnHelper();

const DRAFT_FOLDER_NAME = "__new__";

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

  const draftFolderKey =
    newFolderParent === null ? null : `${newFolderParent}${DRAFT_FOLDER_NAME}/`;
  const {rows, itemsByKey} = React.useMemo(
    () => buildFileTree(files, {draftFolderKey, deletingKey}),
    [files, draftFolderKey, deletingKey]
  );
  const selectedItem = itemsByKey.get(selectedKey) ?? null;

  // Handlers used by the name cells. They are memoized, so that the columns, and the cells Table
  // renders from them, are rebuilt only when the file manager's callback props change.
  const cancelAction = React.useCallback(() => {
    setNewFolderParent(null);
    setDeletingKey(null);
  }, []);

  const toggleFolder = React.useCallback(
    key =>
      setExpanded(old => {
        const {[key]: isExpanded, ...rest} = old;
        return isExpanded ? rest : {...old, [key]: true};
      }),
    []
  );

  const submitNewFolder = React.useCallback(
    (parentKey, name) => {
      const trimmed = name.trim();
      if (!trimmed || trimmed.includes("/") || trimmed.includes("\\")) {
        return;
      }
      const key = `${parentKey}${trimmed}/`;
      setNewFolderParent(null);
      setSelectedKey(key);
      onCreateFolder(key);
    },
    [onCreateFolder]
  );

  const submitDelete = React.useCallback(
    item => {
      setDeletingKey(null);
      setSelectedKey(null);
      if (item.isFolder) {
        onDeleteFolder([item.key]);
      } else {
        onDeleteFile([item.key]);
      }
    },
    [onDeleteFile, onDeleteFolder]
  );

  // Clears the selection when focus leaves the browser. Focus moving within the browser, and the
  // whole window losing focus (e.g. when the user switches apps), are ignored.
  const handleBlur = event => {
    if (!event.currentTarget.contains(event.relatedTarget) && document.hasFocus()) {
      setSelectedKey(null);
      cancelAction();
    }
  };

  const handleRowClick = React.useCallback(
    row => {
      const item = row.original;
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
    [deletingKey, onSelectFile]
  );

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
            onToggleFolder={toggleFolder}
            onSubmitNewFolder={submitNewFolder}
            onSubmitDelete={submitDelete}
            onCancelAction={cancelAction}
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
    [toggleFolder, submitNewFolder, submitDelete, cancelAction]
  );

  // Files dragged from the user's computer are added to the folder they are dropped on, or to
  // the folder holding the file they are dropped on. Dropped anywhere else, they are added to the
  // top folder.
  const canDropFiles = !readOnly && typeof onCreateFiles === "function";

  const dropTargetKey = event => {
    const rowElement = event.target.closest?.(".rt-tbody .rt-tr");
    return rowElement?.querySelector("[data-file-key]")?.dataset.fileKey ?? "";
  };

  const isFileDrag = event => Array.from(event.dataTransfer?.types ?? []).includes("Files");

  const handleDragOver = event => {
    if (!canDropFiles || !isFileDrag(event)) {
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

  // Files dropped anywhere else in the file manager, or on a read-only one, are refused. Otherwise
  // the browser would open the file in the tab, leaving the page.
  const handleRefusedDragOver = event => {
    if (!event.isDefaultPrevented() && isFileDrag(event)) {
      event.preventDefault();
      event.dataTransfer.dropEffect = "none";
    }
  };

  const handleRefusedDrop = event => {
    if (!event.isDefaultPrevented() && isFileDrag(event)) {
      event.preventDefault();
    }
  };

  const handleAddFileClick = () => onActionBarAddFileClick(folderTarget(selectedItem));

  const handleSubmitURLClick = () => onActionBarSubmitURLClick(folderTarget(selectedItem));

  const handleAddFolderClick = () => {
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

  const handleDeleteClick = () => {
    setNewFolderParent(null);
    setDeletingKey(selectedKey);
  };

  const canAddFolder = !disableActions.addFolder && typeof onCreateFolder === "function";
  const canDeleteSelection =
    selectedItem !== null &&
    (selectedItem.isFolder
      ? typeof onDeleteFolder === "function" && !disableActions.deleteFolder
      : typeof onDeleteFile === "function" && !disableActions.deleteFile);

  // tabIndex lets a click anywhere in the browser focus it, so that clicking outside blurs it
  return (
    <div
      className="file-browser"
      tabIndex={-1}
      onBlur={handleBlur}
      onDragOver={handleRefusedDragOver}
      onDrop={handleRefusedDrop}
    >
      <ActionBar
        downloadAllURL={disableActions.downloadAll ? null : downloadAllURL}
        uploadText={I18n.t(isSubmittingItems ? "submit_the" : "upload_the", {item: I18n.t("file")})}
        showDisabledDelete={!readOnly && selectedItem === null}
        onAddFileClick={readOnly ? null : handleAddFileClick}
        onSubmitURLClick={!readOnly && enableUrlSubmit ? handleSubmitURLClick : null}
        onAddFolderClick={!readOnly && canAddFolder ? handleAddFolderClick : null}
        onDeleteClick={!readOnly && canDeleteSelection ? handleDeleteClick : null}
      />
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
          scrollToRowId={draftFolderKey}
        />
      </div>
    </div>
  );
}
