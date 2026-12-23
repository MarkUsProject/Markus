import {FontAwesomeIcon} from "@fortawesome/react-fontawesome";

// A button to confirm deleting a file or folder in the file manager
export default function DeleteConfirmation({onSubmit, onCancel}) {
  return (
    <form
      className="deleting"
      onSubmit={event => {
        event.preventDefault();
        onSubmit();
      }}
      onKeyDown={event => event.key === "Escape" && onCancel()}
      onClick={event => event.stopPropagation()}
    >
      <button type="submit" autoFocus>
        <FontAwesomeIcon icon="fa-solid fa-trash" />
        {I18n.t("submissions.repo_browser.confirm_deletion")}
      </button>
    </form>
  );
}
