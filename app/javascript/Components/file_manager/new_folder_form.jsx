import React from "react";
import {FolderIcon} from "./file_icons";

// The name cell of a new folder's row while the user names it. Clicks inside it do not reach the
// row, like the delete confirmation's.
export default function NewFolderForm({onSubmit, onCancel}) {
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
      onClick={event => event.stopPropagation()}
    >
      <FolderIcon />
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
