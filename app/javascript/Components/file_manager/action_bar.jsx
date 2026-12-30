import React from "react";
import {FontAwesomeIcon} from "@fortawesome/react-fontawesome";

// The links above the file manager's table. An action is shown only when its handler is given, but
// with showDisabledDelete, Delete is shown greyed out when it has no handler.
export default function ActionBar({
  downloadAllURL,
  uploadText,
  showDisabledDelete = false,
  onAddFileClick,
  onSubmitURLClick,
  onAddFolderClick,
  onDeleteClick,
}) {
  const actionLink = (key, icon, text, onClick) => (
    <li key={key}>
      <a
        onClick={event => {
          event.preventDefault();
          onClick();
        }}
        href="#"
        role="button"
      >
        <FontAwesomeIcon icon={icon} />
        {text}
      </a>
    </li>
  );

  const actionItems = [];
  if (downloadAllURL) {
    actionItems.push(
      <li key="action-download-all">
        <a href={downloadAllURL} role="button">
          <FontAwesomeIcon icon="fa-solid fa-download" />
          {I18n.t("download_the", {item: I18n.t("all")})}
        </a>
      </li>
    );
  }
  if (onAddFileClick) {
    actionItems.push(
      actionLink("action-add-file", "fa-solid fa-upload", uploadText, onAddFileClick)
    );
  }
  if (onSubmitURLClick) {
    actionItems.push(
      actionLink(
        "action-add-link",
        "fa-solid fa-link",
        I18n.t("submit_the", {item: I18n.t("submissions.student.link")}),
        onSubmitURLClick
      )
    );
  }
  if (onAddFolderClick) {
    actionItems.push(
      actionLink(
        "action-add-folder",
        "fa-solid fa-folder-plus",
        I18n.t("add_folder"),
        onAddFolderClick
      )
    );
  }
  if (onDeleteClick) {
    actionItems.push(
      actionLink("action-delete", "fa-solid fa-trash", I18n.t("delete"), onDeleteClick)
    );
  } else if (showDisabledDelete) {
    actionItems.push(
      <li key="action-delete" className="disabled">
        <FontAwesomeIcon icon="fa-solid fa-trash" />
        {I18n.t("delete")}
      </li>
    );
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
}
