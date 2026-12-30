import React from "react";
import {FontAwesomeIcon} from "@fortawesome/react-fontawesome";
import mime from "mime/lite";

export function FileIcon({name}) {
  const mimeType = mime.getType(name);
  if (mimeType?.startsWith("image/")) {
    return <FontAwesomeIcon icon="fa-solid fa-file-image" />;
  } else if (mimeType === "application/pdf") {
    return <FontAwesomeIcon icon="fa-solid fa-file-pdf" />;
  } else {
    return <FontAwesomeIcon icon="fa-solid fa-file" />;
  }
}

export function FolderIcon({isOpen = false}) {
  return <FontAwesomeIcon icon={isOpen ? "fa-solid fa-folder-open" : "fa-solid fa-folder"} />;
}
