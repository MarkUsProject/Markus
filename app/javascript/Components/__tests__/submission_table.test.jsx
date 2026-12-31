/***
 * Tests for SubmissionTable Component
 */

import {SubmissionTable} from "../submission_table";
import {render, screen, fireEvent, within} from "@testing-library/react";

jest.mock("@fortawesome/react-fontawesome", () => ({
  FontAwesomeIcon: () => {
    return null;
  },
}));

describe("For the SubmissionTable's display of inactive groups", () => {
  let groups_sample;
  beforeEach(async () => {
    groups_sample = [
      {
        _id: 1,
        max_mark: 21.0,
        group_name: "group_0001",
        tags: [],
        marking_state: "released",
        submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
        result_id: 1,
        final_grade: 12.0,
        members: [
          ["c6scriab", true],
          ["g5dalber", true],
        ],
        grace_credits_used: 1,
      },
      {
        _id: 2,
        max_mark: 21.0,
        group_name: "group_0002",
        tags: [],
        marking_state: "released",
        submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
        result_id: 2,
        final_grade: 7.0,
        members: [
          ["g8butter", false],
          ["g6duparc", false],
        ],
        section: "LEC0101",
        grace_credits_used: 1,
      },
    ];
    fetch.mockReset();
    fetch.mockResolvedValueOnce({
      ok: true,
      json: jest.fn().mockResolvedValueOnce({
        groupings: groups_sample,
        sections: {},
      }),
    });

    render(
      <SubmissionTable
        assignment_id={1}
        course_id={1}
        show_grace_tokens={true}
        show_sections={true}
        is_timed={false}
        is_scanned_exam={false}
        release_with_urls={false}
        can_collect={true}
        can_run_tests={false}
        defaultFiltered={[{id: "", value: ""}]}
      />
    );
    await screen.findByText("group_0002");
  });

  it("contains the correct amount of inactive groups in the hidden tooltip", () => {
    expect(screen.getByTestId("show_inactive_groups_tooltip").getAttribute("title")).toEqual(
      "1 inactive group"
    );
  });

  it("initially does not contain the inactive group", () => {
    expect(screen.queryByText("group_0001")).not.toBeInTheDocument();
  });

  it("contains the inactive group after a single toggle", () => {
    fireEvent.click(screen.getByTestId("show_inactive_groups"));
    expect(screen.queryByText("group_0001")).toBeInTheDocument();
  });

  it("doesn't contain the inactive group after two toggles", () => {
    fireEvent.click(screen.getByTestId("show_inactive_groups"));
    fireEvent.click(screen.getByTestId("show_inactive_groups"));
    expect(screen.queryByText("group_0001")).not.toBeInTheDocument();
  });
});

describe("For the SubmissionTable's display of assigned submissions", () => {
  let component;
  let groups_sample;

  beforeEach(async () => {
    groups_sample = [
      {
        _id: 1,
        max_mark: 21.0,
        group_name: "assigned_group",
        tags: [],
        marking_state: "released",
        submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
        result_id: 1,
        final_grade: 12.0,
        members: [["c6scriab", false]],
        grace_credits_used: 1,
        assigned: true,
      },
      {
        _id: 2,
        max_mark: 21.0,
        group_name: "unassigned_group",
        tags: [],
        marking_state: "released",
        submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
        result_id: 2,
        final_grade: 7.0,
        members: [["g8butter", false]],
        grace_credits_used: 1,
        assigned: false,
      },
    ];
    fetch.mockReset();
    fetch.mockResolvedValueOnce({
      ok: true,
      json: jest.fn().mockResolvedValueOnce({
        groupings: groups_sample,
        sections: {},
      }),
    });

    component = render(
      <SubmissionTable
        assignment_id={1}
        course_id={1}
        show_grace_tokens={true}
        show_sections={true}
        is_timed={false}
        is_scanned_exam={false}
        release_with_urls={false}
        can_collect={true}
        can_run_tests={false}
        can_view_assigned_submissions_only={true}
        initial_show_assigned_submissions_only={true}
        defaultFiltered={[{id: "", value: ""}]}
      />
    );
    await screen.findByText("assigned_group");
  });

  it("contains the correct amount of assigned submissions in the hidden tooltip", () => {
    expect(
      screen.getByTestId("show_assigned_submissions_only_tooltip").getAttribute("title")
    ).toEqual("1 assigned submission");
  });

  it("uses the instructor-specific assigned submissions label", () => {
    expect(screen.getByLabelText("Display only my assigned submissions")).toBeInTheDocument();
  });

  it("initially displays only assigned submissions", () => {
    expect(screen.getByText("assigned_group")).toBeInTheDocument();
    expect(screen.queryByText("unassigned_group")).not.toBeInTheDocument();
  });

  it("displays all submissions after a single toggle", () => {
    fireEvent.click(screen.getByTestId("show_assigned_submissions_only"));
    expect(screen.getByText("assigned_group")).toBeInTheDocument();
    expect(screen.getByText("unassigned_group")).toBeInTheDocument();
  });

  it("only displays assigned submissions after two toggles", () => {
    fireEvent.click(screen.getByTestId("show_assigned_submissions_only"));
    fireEvent.click(screen.getByTestId("show_assigned_submissions_only"));
    expect(screen.getByText("assigned_group")).toBeInTheDocument();
    expect(screen.queryByText("unassigned_group")).not.toBeInTheDocument();
  });

  it("initially displays all submissions when assigned-only is disabled", async () => {
    component.unmount();
    fetch.mockReset();
    fetch.mockResolvedValueOnce({
      ok: true,
      json: jest.fn().mockResolvedValueOnce({
        groupings: groups_sample,
        sections: {},
      }),
    });

    render(
      <SubmissionTable
        assignment_id={1}
        course_id={1}
        show_grace_tokens={true}
        show_sections={true}
        is_timed={false}
        is_scanned_exam={false}
        release_with_urls={false}
        can_collect={true}
        can_run_tests={false}
        can_view_assigned_submissions_only={true}
        initial_show_assigned_submissions_only={false}
        defaultFiltered={[{id: "", value: ""}]}
      />
    );
    await screen.findByText("unassigned_group");

    expect(screen.getByTestId("show_assigned_submissions_only")).not.toBeChecked();
    expect(screen.getByText("assigned_group")).toBeInTheDocument();
  });

  it("does not display the assigned submissions filter when it is unavailable", async () => {
    component.unmount();
    fetch.mockReset();
    fetch.mockResolvedValueOnce({
      ok: true,
      json: jest.fn().mockResolvedValueOnce({
        groupings: groups_sample,
        sections: {},
      }),
    });

    render(
      <SubmissionTable
        assignment_id={1}
        course_id={1}
        show_grace_tokens={true}
        show_sections={true}
        is_timed={false}
        is_scanned_exam={false}
        release_with_urls={false}
        can_collect={true}
        can_run_tests={false}
        can_view_assigned_submissions_only={false}
        initial_show_assigned_submissions_only={false}
        defaultFiltered={[{id: "", value: ""}]}
      />
    );
    await screen.findByText("unassigned_group");

    expect(screen.queryByTestId("show_assigned_submissions_only")).not.toBeInTheDocument();
  });
});

describe("For the SubmissionTable's group name search", () => {
  beforeEach(async () => {
    const groups_sample = [
      {
        _id: 1,
        max_mark: 21.0,
        group_name: "Alpha_group",
        tags: [],
        marking_state: "released",
        submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
        result_id: 1,
        final_grade: 12.0,
        members: [["c1abc", false]],
        grace_credits_used: 0,
      },
      {
        _id: 2,
        max_mark: 21.0,
        group_name: "alpha_lower",
        tags: [],
        marking_state: "released",
        submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
        result_id: 2,
        final_grade: 12.0,
        members: [["c2abc", false]],
        grace_credits_used: 0,
      },
      {
        _id: 3,
        max_mark: 21.0,
        group_name: "Beta_group",
        tags: [],
        marking_state: "released",
        submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
        result_id: 3,
        final_grade: 12.0,
        members: [["c3abc", false]],
        grace_credits_used: 0,
      },
    ];
    fetch.mockReset();
    fetch.mockResolvedValueOnce({
      ok: true,
      json: jest.fn().mockResolvedValueOnce({
        groupings: groups_sample,
        sections: {},
      }),
    });

    render(
      <SubmissionTable
        assignment_id={1}
        course_id={1}
        show_grace_tokens={true}
        show_sections={true}
        is_timed={false}
        is_scanned_exam={false}
        release_with_urls={false}
        can_collect={true}
        can_run_tests={false}
        defaultFiltered={[{id: "", value: ""}]}
      />
    );
    await screen.findByText("Alpha_group");
  });

  it("is case-insensitive by default", () => {
    const groupSearch = screen.getByRole("textbox", {
      name: `${I18n.t("search")} ${I18n.t("activerecord.models.group.one")}`,
    });
    fireEvent.change(groupSearch, {target: {value: "alpha"}});

    expect(screen.getByText("Alpha_group")).toBeInTheDocument();
    expect(screen.getByText("alpha_lower")).toBeInTheDocument();
    expect(screen.queryByText("Beta_group")).not.toBeInTheDocument();
  });

  it("becomes case-sensitive when the toggle is checked", () => {
    fireEvent.click(screen.getByTestId("group_name_case_sensitive"));

    const groupSearch = screen.getByRole("textbox", {
      name: `${I18n.t("search")} ${I18n.t("activerecord.models.group.one")}`,
    });
    fireEvent.change(groupSearch, {target: {value: "Alpha"}});

    expect(screen.getByText("Alpha_group")).toBeInTheDocument();
    expect(screen.queryByText("alpha_lower")).not.toBeInTheDocument();
    expect(screen.queryByText("Beta_group")).not.toBeInTheDocument();
  });

  it("returns to case-insensitive when toggled back off", () => {
    const toggle = screen.getByTestId("group_name_case_sensitive");
    fireEvent.click(toggle); // on
    fireEvent.click(toggle); // off again

    const groupSearch = screen.getByRole("textbox", {
      name: `${I18n.t("search")} ${I18n.t("activerecord.models.group.one")}`,
    });
    fireEvent.change(groupSearch, {target: {value: "alpha"}});

    expect(screen.getByText("Alpha_group")).toBeInTheDocument();
    expect(screen.getByText("alpha_lower")).toBeInTheDocument();
    expect(screen.queryByText("Beta_group")).not.toBeInTheDocument();
  });
});

describe("For the SubmissionTable's columns, filters, and selection", () => {
  const groups_sample = [
    {
      _id: 1,
      max_mark: 10.0,
      group_name: "group_b",
      tags: ["late"],
      marking_state: "complete",
      submission_time: "Monday, March 25, 2024, 01:49:14 PM EDT",
      result_id: 1,
      final_grade: 5.0,
      members: [["s1", false]],
      section: "LEC0101",
      grace_credits_used: 1,
    },
    {
      _id: 2,
      max_mark: 10.0,
      group_name: "group_a",
      tags: [],
      marking_state: "remark",
      submission_time: "Tuesday, March 26, 2024, 01:49:14 PM EDT",
      result_id: 2,
      final_grade: 8.0,
      members: [["s2", false]],
      section: "LEC0102",
      grace_credits_used: 11,
    },
    {
      _id: 3,
      max_mark: 10.0,
      group_name: "group_c",
      tags: [],
      marking_state: "not_collected",
      members: [["s3", false]],
    },
  ];

  const renderSubmissionTable = async (props = {}) => {
    fetch.mockReset();
    fetch.mockResolvedValueOnce({
      ok: true,
      json: jest.fn().mockResolvedValueOnce({
        groupings: groups_sample,
        sections: {1: "LEC0101", 2: "LEC0102", 3: "LEC0201"},
      }),
    });

    const result = render(
      <SubmissionTable
        assignment_id={1}
        course_id={1}
        show_grace_tokens={false}
        show_sections={true}
        is_timed={false}
        is_scanned_exam={false}
        release_with_urls={false}
        can_collect={true}
        can_run_tests={false}
        defaultFiltered={[{id: "", value: ""}]}
        {...props}
      />
    );
    await screen.findByText("group_a (s2)");
    return result;
  };

  const visibleGroupNames = container =>
    Array.from(container.querySelectorAll(".rt-tbody .rt-tr")).map(
      row => within(row).getByRole("rowheader").textContent
    );

  it("sorts groups by name", async () => {
    const {container} = await renderSubmissionTable();

    expect(visibleGroupNames(container)).toEqual(["group_a (s2)", "group_b (s1)", "group_c (s3)"]);
  });

  it("searches group members as well as group names", async () => {
    const {container} = await renderSubmissionTable();

    const groupSearch = screen.getByRole("textbox", {
      name: `${I18n.t("search")} ${I18n.t("activerecord.models.group.one")}`,
    });
    fireEvent.change(groupSearch, {target: {value: "s3"}});

    expect(visibleGroupNames(container)).toEqual(["group_c (s3)"]);
  });

  it("filters by marking state, with the number of groups in each state", async () => {
    const {container} = await renderSubmissionTable();

    const markingStateFilter = screen.getByRole("combobox", {
      name: I18n.t("activerecord.attributes.result.marking_state"),
    });
    const remark = I18n.t("submissions.state.remark_requested");
    expect(
      within(markingStateFilter).getByRole("option", {name: `${remark} (1)`})
    ).toBeInTheDocument();
    fireEvent.change(markingStateFilter, {target: {value: "remark"}});

    expect(visibleGroupNames(container)).toEqual(["group_a (s2)"]);
  });

  it("lists every marking state in the filter, including those no group is in", async () => {
    await renderSubmissionTable();

    const markingStateFilter = screen.getByRole("combobox", {
      name: I18n.t("activerecord.attributes.result.marking_state"),
    });
    expect(
      within(markingStateFilter).getByRole("option", {
        name: `${I18n.t("submissions.state.released")} (0)`,
      })
    ).toBeInTheDocument();
  });

  it("lists every section in the filter, including those no group is in", async () => {
    await renderSubmissionTable();

    const sectionFilter = screen.getByRole("combobox", {
      name: I18n.t("activerecord.models.section", {count: 1}),
    });
    expect(within(sectionFilter).getByRole("option", {name: "LEC0201 (0)"})).toBeInTheDocument();
  });

  it("filters by the exact number of grace credits used", async () => {
    const {container} = await renderSubmissionTable({show_grace_tokens: true});

    const graceCreditsSearch = screen.getByRole("textbox", {
      name: `${I18n.t("search")} ${I18n.t("submissions.grace_credits_used")}`,
    });
    fireEvent.change(graceCreditsSearch, {target: {value: "1"}});

    expect(visibleGroupNames(container)).toEqual(["group_b (s1)"]);
  });

  it("filters by whether files were collected", async () => {
    const {container} = await renderSubmissionTable();

    const collectedFilter = screen.getByRole("combobox", {name: I18n.t("submissions.commit_date")});
    fireEvent.change(collectedFilter, {
      target: {value: I18n.t("submissions.commit_date_filter.not_collected")},
    });

    expect(visibleGroupNames(container)).toEqual(["group_c (s3)"]);
  });

  it("filters by section", async () => {
    const {container} = await renderSubmissionTable();

    const sectionFilter = screen.getByRole("combobox", {
      name: I18n.t("activerecord.models.section", {count: 1}),
    });
    fireEvent.change(sectionFilter, {target: {value: "LEC0101"}});

    expect(visibleGroupNames(container)).toEqual(["group_b (s1)"]);
  });

  it("shows only the group's name when the group has no members", async () => {
    groups_sample.push({
      _id: 5,
      max_mark: 10.0,
      group_name: "group_d",
      tags: [],
      marking_state: "not_collected",
      members: [],
    });
    try {
      const {container} = await renderSubmissionTable();

      expect(visibleGroupNames(container)).toContain("group_d");
    } finally {
      groups_sample.pop();
    }
  });

  it("does not repeat the name of a group's only member when the group has that name", async () => {
    groups_sample.push({
      _id: 4,
      max_mark: 10.0,
      group_name: "s4",
      tags: [],
      marking_state: "not_collected",
      members: [["s4", false]],
    });
    try {
      const {container} = await renderSubmissionTable();

      expect(visibleGroupNames(container)).toContain("s4");
    } finally {
      groups_sample.pop();
    }
  });

  it("shows each group's total mark and tags", async () => {
    await renderSubmissionTable();

    expect(screen.getByText("5 / 10")).toBeInTheDocument();
    expect(screen.getByText("- / 10")).toBeInTheDocument();
    expect(screen.getByText("late")).toBeInTheDocument();
  });

  it("highlights collected submissions", async () => {
    const {container} = await renderSubmissionTable();

    const rows = container.querySelectorAll(".rt-tbody .rt-tr");
    expect(rows[0]).toHaveClass("-success");
    expect(rows[1]).toHaveClass("-success");
    expect(rows[2]).not.toHaveClass("-success");
  });

  it("applies the marking state filter given in the URL", async () => {
    const {container} = await renderSubmissionTable({
      defaultFiltered: [{id: "marking_state", value: "remark"}],
    });

    expect(visibleGroupNames(container)).toEqual(["group_a (s2)"]);
  });

  it("acts on the selected groups", async () => {
    const post = jest.spyOn($, "post").mockReturnValue({then: jest.fn()});
    await renderSubmissionTable();

    const completeButton = screen.getByRole("button", {name: I18n.t("results.set_to_complete")});
    expect(completeButton).toBeDisabled();

    fireEvent.click(
      screen.getByRole("checkbox", {name: `${I18n.t("table.select_row")} group_b (s1)`})
    );
    expect(completeButton).toBeEnabled();
    fireEvent.click(completeButton);

    expect(post).toHaveBeenCalledWith(
      expect.objectContaining({data: {groupings: [1], marking_state: "complete"}})
    );
    post.mockRestore();
  });
});
