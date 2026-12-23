import React from "react";
import {FontAwesomeIcon} from "@fortawesome/react-fontawesome";
import {FileIcon, FolderIcon} from "./file_icons";
import NewFolderForm from "./new_folder_form";
import DeleteConfirmation from "./delete_confirmation";

// The cell in a row's name column. actions is a ref to the file manager's latest actions.
export default function NameCell({item, depth, isExpanded, actions}) {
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
      <>
        {item.isFolder ? <FolderIcon isOpen={isExpanded} /> : <FileIcon name={item.name} />}
        <span>{item.name}</span>
        <DeleteConfirmation
          onSubmit={() => actions.current.submitDelete(item)}
          onCancel={() => actions.current.cancelAction()}
        />
      </>
    );
  } else if (item.isFolder) {
    content = (
      <button
        type="button"
        className="file-browser-name folder-name"
        aria-expanded={isExpanded}
        onClick={() => actions.current.toggleFolder(item.key)}
      >
        <FolderIcon isOpen={isExpanded} />
        {item.name}
      </button>
    );
  } else {
    content = (
      <>
        <FileIcon name={item.name} />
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
    <div className="name-cell" data-file-key={item.key} style={{"--depth": depth}}>
      {content}
    </div>
  );
}
