import React from "react";
import Modal from "react-modal";

class DownloadTestResultsModal extends React.Component {
  constructor(props) {
    super(props);
    this.state = {
      runBy: "instructor",
      latest: true,
      format: "json",
    };
  }

  componentDidMount() {
    Modal.setAppElement("body");
  }

  handleLatestChange = event => {
    const latest = event.target.value === "true";
    this.setState(prevState => ({
      latest,
      // CSV is only available for the latest test runs
      format: latest ? prevState.format : "json",
    }));
  };

  // Close the modal only after the browser has started submitting the form: closing it during the
  // submit event removes the form from the page, which cancels the submission.
  handleSubmit = () => {
    setTimeout(this.props.onRequestClose, 0);
  };

  render() {
    return (
      <Modal
        className="react-modal markus-dialog"
        isOpen={this.props.isOpen}
        onRequestClose={this.props.onRequestClose}
      >
        <h2>
          {I18n.t("download_the", {
            item: I18n.t("activerecord.models.test_result.other"),
          })}
        </h2>
        <form
          method="get"
          action={Routes.download_test_results_course_assignment_path(
            this.props.course_id,
            this.props.assignment_id,
            {format: "zip"}
          )}
          onSubmit={this.handleSubmit}
        >
          <div className="modal-container-vertical">
            <p>{I18n.t("automated_tests.download_test_results_description")}</p>
            <input
              type="hidden"
              name="student_run"
              value={String(this.state.runBy !== "instructor")}
            />
            <input
              type="hidden"
              name="instructor_run"
              value={String(this.state.runBy !== "student")}
            />
            <p>
              <label htmlFor="download-test-results-run-by">
                {I18n.t("activerecord.attributes.test_run.user")}
              </label>
              <select
                id="download-test-results-run-by"
                value={this.state.runBy}
                onChange={event => this.setState({runBy: event.target.value})}
              >
                <option value="all">{I18n.t("all")}</option>
                <option value="student">{I18n.t("activerecord.models.student.other")}</option>
                <option value="instructor">{I18n.t("activerecord.models.instructor.other")}</option>
              </select>
            </p>
            <p>
              <label htmlFor="download-test-results-latest">
                {I18n.t("automated_tests.test_run_time")}
              </label>
              <select
                id="download-test-results-latest"
                name="latest"
                value={String(this.state.latest)}
                onChange={this.handleLatestChange}
              >
                <option value="false">{I18n.t("all")}</option>
                <option value="true">{I18n.t("latest")}</option>
              </select>
            </p>
            <p>
              <label htmlFor="download-test-results-format">{I18n.t("file_format")}</label>
              <select
                id="download-test-results-format"
                name="file_format"
                value={this.state.format}
                onChange={event => this.setState({format: event.target.value})}
              >
                <option value="json">{I18n.t("format.json")}</option>
                <option value="csv" disabled={!this.state.latest}>
                  {I18n.t("format.csv")}
                </option>
              </select>
            </p>
            <section className="dialog-actions">
              <input type="submit" value={I18n.t("download")} />
              <input onClick={this.props.onRequestClose} type="reset" value={I18n.t("cancel")} />
            </section>
          </div>
        </form>
      </Modal>
    );
  }
}

export default DownloadTestResultsModal;
