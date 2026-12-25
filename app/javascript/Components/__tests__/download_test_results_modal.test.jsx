import * as React from "react";
import {render, screen, fireEvent} from "@testing-library/react";
import DownloadTestResultsModal from "../Modals/download_test_results_modal";
import {beforeEach, describe, expect, it} from "@jest/globals";

describe("DownloadTestResultsModal", () => {
  let props;

  const runBySelect = () => screen.getByLabelText(I18n.t("activerecord.attributes.test_run.user"));
  const latestSelect = () => screen.getByLabelText(I18n.t("automated_tests.test_run_time"));
  const formatSelect = () => screen.getByLabelText(I18n.t("file_format"));
  const form = () => screen.getByDisplayValue(I18n.t("download")).closest("form");
  const formParams = () => new URLSearchParams(new FormData(form()));

  beforeEach(() => {
    props = {
      isOpen: true,
      onRequestClose: jest.fn(),
      course_id: 1,
      assignment_id: 2,
    };
    render(<DownloadTestResultsModal {...props} />);
  });

  describe("Initial state", () => {
    it("should render the title and description", () => {
      expect(
        screen.getByText(
          I18n.t("download_the", {item: I18n.t("activerecord.models.test_result.other")})
        )
      ).toBeInTheDocument();
      expect(
        screen.getByText(I18n.t("automated_tests.download_test_results_description"))
      ).toBeInTheDocument();
    });

    it("should default to the latest instructor test runs in JSON format", () => {
      expect(runBySelect()).toHaveValue("instructor");
      expect(latestSelect()).toHaveValue("true");
      expect(formatSelect()).toHaveValue("json");
    });

    it("should submit a GET request to the ZIP download path", () => {
      expect(form()).toHaveAttribute("method", "get");
      expect(form().getAttribute("action")).toEqual(
        Routes.download_test_results_course_assignment_path(1, 2, {format: "zip"})
      );
    });
  });

  describe("Run by selection", () => {
    it.each([
      ["all", "true", "true"],
      ["student", "true", "false"],
      ["instructor", "false", "true"],
    ])(
      "should send the %s selection as student_run and instructor_run",
      (value, studentRun, instructorRun) => {
        fireEvent.change(runBySelect(), {target: {value}});

        expect(formParams().get("student_run")).toEqual(studentRun);
        expect(formParams().get("instructor_run")).toEqual(instructorRun);
      }
    );
  });

  describe("Test run time selection", () => {
    it.each([
      ["false", "false"],
      ["true", "true"],
    ])("should send latest=%s", (value, expected) => {
      fireEvent.change(latestSelect(), {target: {value}});

      expect(formParams().get("latest")).toEqual(expected);
    });
  });

  describe("File format selection", () => {
    it.each(["json", "csv"])(
      "should send file_format=%s and still submit to the ZIP download path",
      format => {
        fireEvent.change(formatSelect(), {target: {value: format}});

        expect(formParams().get("file_format")).toEqual(format);
        expect(form().getAttribute("action")).toEqual(
          Routes.download_test_results_course_assignment_path(1, 2, {format: "zip"})
        );
      }
    );

    it("should only offer JSON and CSV", () => {
      const options = Array.from(formatSelect().options).map(option => option.value);
      expect(options).toEqual(["json", "csv"]);
    });

    it("should disable CSV when all test runs are selected", () => {
      fireEvent.change(latestSelect(), {target: {value: "false"}});

      expect(screen.getByRole("option", {name: I18n.t("format.csv"), hidden: true})).toBeDisabled();
    });

    it("should enable CSV when the latest test runs are selected", () => {
      expect(
        screen.getByRole("option", {name: I18n.t("format.csv"), hidden: true})
      ).not.toBeDisabled();
    });

    it("should switch from CSV to JSON when all test runs are selected", () => {
      fireEvent.change(formatSelect(), {target: {value: "csv"}});
      fireEvent.change(latestSelect(), {target: {value: "false"}});

      expect(formatSelect()).toHaveValue("json");
    });
  });

  describe("Modal interaction", () => {
    it("should call onRequestClose when Cancel is clicked", () => {
      fireEvent.click(screen.getByDisplayValue(I18n.t("cancel")));

      expect(props.onRequestClose).toHaveBeenCalled();
    });

    it("should call onRequestClose only after the form submission has started", () => {
      jest.useFakeTimers();
      try {
        fireEvent.submit(form());
        // Closing during the submit event would remove the form and cancel the submission
        expect(props.onRequestClose).not.toHaveBeenCalled();

        jest.runAllTimers();
        expect(props.onRequestClose).toHaveBeenCalled();
      } finally {
        jest.useRealTimers();
      }
    });
  });
});
