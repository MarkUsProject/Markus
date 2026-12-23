import React from "react";
import {FontAwesomeIcon} from "@fortawesome/react-fontawesome";
import {FolderIcon} from "./file_icons";

// The name cell of a file or folder's row while the user confirms deleting it. Clicks inside it
// do not reach the row, which would select the item again before it is deleted.
export default function DeleteConfirmation({item, onSubmit, onCancel}) {
  return (
    <form
      className="deleting"
      onSubmit={event => {
        event.preventDefault();
        onSubmit(item);
      }}
      onKeyDown={event => event.key === "Escape" && onCancel()}
      onClick={event => event.stopPropagation()}
    >
      {item.isFolder ? (
        <span>
          <FolderIcon />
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
