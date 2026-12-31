import {act, configure, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import ReleaseUrlsModal from "../Modals/release_urls_modal";
import {SubmissionTable} from "../submission_table";

// The modal's app element is the body, so everything on the page is aria-hidden while it is open
beforeAll(() => configure({defaultHidden: true}));
afterAll(() => configure({defaultHidden: false}));

const groupings = [
  {
    _id: 1,
    group_name: "group_b",
    members: [["s1", false]],
    tags: [],
    marking_state: "released",
    result_id: 11,
    result_view_token: "token_b",
    result_view_token_expiry: null,
  },
  {
    _id: 2,
    group_name: "Group_a",
    members: [["s2", false]],
    tags: [],
    marking_state: "released",
    result_id: 12,
    result_view_token: "token_a",
    result_view_token_expiry: "2030-01-01T12:00:00.000Z",
  },
];

const getGroupNames = container =>
  within(container)
    .getAllByRole("rowheader")
    .map(cell => cell.textContent);

const getModalRow = name =>
  within(screen.getByRole("dialog")).getByRole("rowheader", {name}).closest(".rt-tr-group");

describe("ReleaseUrlsModal", () => {
  let props;

  beforeEach(() => {
    props = {
      isOpen: true,
      data: groupings,
      course_id: 1,
      assignment_id: 2,
      refreshViewTokens: jest.fn(),
      refreshViewTokenExpiry: jest.fn(),
      onRequestClose: jest.fn(),
    };
  });

  it("displays each group with its members and release token, sorted by group name", () => {
    render(<ReleaseUrlsModal {...props} />);

    expect(getGroupNames(screen.getByRole("dialog"))).toEqual(["Group_a (s2)", "group_b (s1)"]);
    expect(within(getModalRow("Group_a (s2)")).getByText("token_a")).toBeInTheDocument();
    expect(within(getModalRow("group_b (s1)")).getByText("token_b")).toBeInTheDocument();
  });

  it("displays a message when there are no release tokens", () => {
    render(<ReleaseUrlsModal {...props} data={[]} />);

    expect(screen.getByText(I18n.t("table.no_data"))).toBeInTheDocument();
  });

  it("filters by group name and member user name", () => {
    render(<ReleaseUrlsModal {...props} />);
    const search = screen.getByRole("textbox", {
      name: `${I18n.t("search")} ${I18n.t("activerecord.models.group.one")}`,
    });

    fireEvent.change(search, {target: {value: "group_a"}});
    expect(getGroupNames(screen.getByRole("dialog"))).toEqual(["Group_a (s2)"]);

    fireEvent.change(search, {target: {value: "s1"}});
    expect(getGroupNames(screen.getByRole("dialog"))).toEqual(["group_b (s1)"]);

    fireEvent.change(search, {target: {value: ""}});
    expect(getGroupNames(screen.getByRole("dialog"))).toHaveLength(2);
  });

  it("filters case-sensitively when the toggle is checked", () => {
    render(<ReleaseUrlsModal {...props} />);
    const search = screen.getByRole("textbox", {
      name: `${I18n.t("search")} ${I18n.t("activerecord.models.group.one")}`,
    });

    fireEvent.click(screen.getByTestId("group_name_case_sensitive"));
    fireEvent.change(search, {target: {value: "group"}});

    expect(getGroupNames(screen.getByRole("dialog"))).toEqual(["group_b (s1)"]);
  });

  it("displays the release URL when a row is expanded", async () => {
    render(<ReleaseUrlsModal {...props} />);
    const row = getModalRow("Group_a (s2)");
    const url = Routes.view_marks_course_result_url(1, 12, {view_token: "token_a"});
    expect(row).not.toHaveTextContent(url);

    await userEvent.click(within(row).getByTestId("expander-button"));

    expect(row).toHaveTextContent(url);
  });

  it("does not allow a row without a release token to be expanded", () => {
    render(<ReleaseUrlsModal {...props} data={[{...groupings[0], result_view_token: null}]} />);

    expect(screen.queryByTestId("expander-button")).not.toBeInTheDocument();
  });
});

describe("ReleaseUrlsModal in the SubmissionTable", () => {
  let request;

  beforeEach(async () => {
    fetch.mockReset();
    fetch.mockResolvedValueOnce({
      ok: true,
      json: jest.fn().mockResolvedValueOnce({groupings, sections: {}}),
    });
    request = $.Deferred();
    jest.spyOn($, "ajax").mockReturnValue(request);
    jest.spyOn(window, "confirm").mockReturnValue(true);

    render(
      <SubmissionTable
        assignment_id={2}
        course_id={1}
        show_grace_tokens={false}
        show_sections={false}
        is_timed={false}
        is_scanned_exam={false}
        release_with_urls={true}
        can_collect={true}
        can_run_tests={false}
        defaultFiltered={[{id: "", value: ""}]}
      />
    );
    await screen.findByText("group_b (s1)");
    await userEvent.click(screen.getByRole("checkbox", {name: I18n.t("table.select_all_rows")}));
    await userEvent.click(
      screen.getByRole("button", {name: I18n.t("submissions.show_release_tokens")})
    );
  });

  afterEach(() => jest.restoreAllMocks());

  it("displays a group's new release token after it is refreshed", async () => {
    await userEvent.click(within(getModalRow("Group_a (s2)")).getByTitle(I18n.t("refresh")));
    expect($.ajax).toHaveBeenCalledWith({
      type: "PUT",
      url: Routes.refresh_view_tokens_course_assignment_results_url(1, 2, {result_ids: [12]}),
    });

    await act(async () => request.resolve({12: "new_token"}));

    await waitFor(() =>
      expect(within(getModalRow("Group_a (s2)")).getByText("new_token")).toBeInTheDocument()
    );
    expect(screen.queryByText("token_a")).not.toBeInTheDocument();
    expect(screen.getByText("token_b")).toBeInTheDocument();
  });

  it("displays a group's new expiry date after it is updated", async () => {
    const getExpiryInput = () => getModalRow("Group_a (s2)").querySelector(".flatpickr-input");
    expect(getExpiryInput()).toHaveValue("2030-01-01T12:00:00.000Z");

    const picker = getExpiryInput()._flatpickr;
    act(() => {
      picker.open();
      picker.close();
    });
    expect($.ajax).toHaveBeenCalledTimes(1);

    await act(async () => request.resolve({12: "2030-01-15T12:00:00.000Z"}));

    await waitFor(() => expect(getExpiryInput()).toHaveValue("2030-01-15T12:00:00.000Z"));
  });
});
