import React from "react";
import {createRoot} from "react-dom/client";
import {FontAwesomeIcon} from "@fortawesome/react-fontawesome";

import {createColumnHelper} from "@tanstack/react-table";

import Table from "./table/table";
import {caseSensitiveIncludes, dateSort} from "./Helpers/table_helpers";
import CollectSubmissionsModal from "./Modals/collect_submissions_modal";
import ReleaseUrlsModal from "./Modals/release_urls_modal";
import consumer from "../channels/consumer";
import {renderFlashMessages} from "../common/flash";

const columnHelper = createColumnHelper();

const MARKING_STATE_LABEL_KEYS = {
  before_due_date: "submissions.state.before_due_date",
  not_collected: "submissions.state.not_collected",
  incomplete: "submissions.state.in_progress",
  complete: "submissions.state.complete",
  released: "submissions.state.released",
  remark: "submissions.state.remark_requested",
};

function markingStateLabel(markingState) {
  const key = MARKING_STATE_LABEL_KEYS[markingState];
  return key ? I18n.t(key) : markingState;
}

// The group's name, followed by its members' user names unless its only member has the group's name
function groupNameWithMembers(groupName, members) {
  if (!members || (members.length === 1 && groupName === members[0][0])) {
    return groupName;
  }
  return `${groupName} (${members.map(m => m[0]).join(", ")})`;
}

// Whether the group's name or one of its members' user names includes the search text
function groupMatches(grouping, searchText, caseSensitive) {
  return (
    caseSensitiveIncludes(grouping.group_name, searchText, caseSensitive) ||
    (!!grouping.members &&
      grouping.members.some(member => caseSensitiveIncludes(member[0], searchText, caseSensitive)))
  );
}

class SubmissionTable extends React.Component {
  constructor(props) {
    super(props);
    const columns = this.getColumns({});
    this.state = {
      groupings: [],
      loading: true,
      showCollectSubmissionsModal: false,
      showReleaseUrlsModal: false,
      inactiveGroupsCount: 0,
      assignedSubmissionsCount: 0,
      showInactiveGroups: false,
      showAssignedSubmissionsOnly: props.initial_show_assigned_submissions_only,
      filtered: this.visibilityFilters(
        this.defaultFiltered(columns),
        false,
        props.initial_show_assigned_submissions_only
      ),
      rowSelection: {},
      columns,
    };
  }

  // The filters given in the page's URL, for columns that can be filtered
  defaultFiltered = columns => {
    const filterableColumnIds = columns
      .filter(
        column => (column.accessorKey || column.accessorFn) && column.enableColumnFilter !== false
      )
      .map(column => column.id);
    return (this.props.defaultFiltered || []).filter(
      filter => filterableColumnIds.includes(filter.id) && filter.value
    );
  };

  getSelectedRows = () => {
    return Object.keys(this.state.rowSelection).map(id => Number(id));
  };

  resetSelection = () => {
    this.setState({rowSelection: {}});
  };

  componentDidMount() {
    this.fetchData();
    this.createChannelSubscriptions();
  }

  fetchData = () => {
    fetch(
      Routes.course_assignment_submissions_path(this.props.course_id, this.props.assignment_id),
      {
        headers: {
          Accept: "application/json",
        },
      }
    )
      .then(response => {
        if (response.ok) {
          return response.json();
        }
      })
      .then(res => {
        this.resetSelection();

        let inactive_groups_count = 0;
        let assigned_submissions_count = 0;
        res.groupings.forEach(group => {
          if (group.members.length && group.members.every(member => member[1])) {
            group.inactive = true;
            inactive_groups_count++;
          } else {
            group.inactive = false;
          }
          if (group.assigned) {
            assigned_submissions_count++;
          }
        });

        this.setState({
          groupings: res.groupings,
          loading: false,
          inactiveGroupsCount: inactive_groups_count,
          assignedSubmissionsCount: assigned_submissions_count,
          columns: this.getColumns(res.sections),
        });
      });
  };

  visibilityFilters = (filtered, showInactiveGroups, showAssignedSubmissionsOnly) => {
    const updated = filtered.filter(filter => filter.id !== "inactive" && filter.id !== "assigned");

    if (!showInactiveGroups) {
      updated.push({id: "inactive", value: false});
    }
    if (showAssignedSubmissionsOnly) {
      updated.push({id: "assigned", value: true});
    }

    return updated;
  };

  onFilteredChange = updaterOrValue => {
    this.setState(state => ({
      filtered:
        typeof updaterOrValue === "function" ? updaterOrValue(state.filtered) : updaterOrValue,
    }));
  };

  onRowSelectionChange = updaterOrValue => {
    this.setState(state => ({
      rowSelection:
        typeof updaterOrValue === "function" ? updaterOrValue(state.rowSelection) : updaterOrValue,
    }));
  };

  // react-table v6 filterMethod for the group name column of ReleaseUrlsModal
  groupNameFilter = (filter, row) => {
    const {filterValue, caseSensitive} = filter.value;
    if (filterValue) {
      return groupMatches(row._original, filterValue, caseSensitive);
    } else {
      return true;
    }
  };

  getColumns = sections => [
    columnHelper.accessor("inactive", {id: "inactive"}),
    columnHelper.accessor("assigned", {id: "assigned"}),
    columnHelper.accessor("group_name", {
      id: "group_name",
      header: () => I18n.t("activerecord.models.group.one"),
      cell: ({getValue, row}) => {
        const group_name = groupNameWithMembers(getValue(), row.original.members);
        if (row.original.result_id) {
          const result_url = Routes.edit_course_result_path(
            this.props.course_id,
            row.original.result_id
          );
          return <a href={result_url}>{group_name}</a>;
        } else {
          return group_name;
        }
      },
      minSize: 170,
      meta: {filterVariant: "case-sensitive-text", rowheader: true},
      filterFn: (row, columnId, filterValue) => {
        if (!filterValue?.value) {
          return true;
        }
        return groupMatches(row.original, filterValue.value, filterValue.caseSensitive);
      },
    }),
    columnHelper.display({
      id: "repository",
      header: () => I18n.t("submissions.repo_browser.repository"),
      cell: ({row}) => (
        <a
          href={Routes.repo_browser_course_assignment_submissions_path(
            this.props.course_id,
            this.props.assignment_id,
            {
              grouping_id: row.original._id,
            }
          )}
        >
          {row.original.group_name}
        </a>
      ),
      minSize: 80,
    }),
    ...(this.props.show_sections
      ? [
          columnHelper.accessor("section", {
            id: "section",
            header: () => I18n.t("activerecord.models.section", {count: 1}),
            minSize: 70,
            filterFn: "equalsString",
            meta: {
              filterVariant: "select",
              filterOptions: Object.values(sections).map(name => ({value: name, text: name})),
            },
          }),
        ]
      : []),
    ...(this.props.is_timed
      ? [
          columnHelper.accessor("start_time", {
            id: "start_time",
            header: () => I18n.t("activerecord.attributes.assignment.start_time"),
            enableColumnFilter: false,
            sortingFn: (rowA, rowB, columnId) =>
              dateSort(rowA.getValue(columnId), rowB.getValue(columnId)),
          }),
        ]
      : []),
    // Filtered by whether the submission was collected, and sorted by its date
    columnHelper.accessor(
      row =>
        row.submission_time
          ? I18n.t("submissions.commit_date_filter.collected")
          : I18n.t("submissions.commit_date_filter.not_collected"),
      {
        id: "submission_time",
        header: () => I18n.t("submissions.commit_date"),
        cell: ({row}) => row.original.submission_time,
        sortingFn: (rowA, rowB) =>
          dateSort(rowA.original.submission_time, rowB.original.submission_time),
        filterFn: "equalsString",
        meta: {filterVariant: "select"},
      }
    ),
    ...(this.props.show_grace_tokens
      ? [
          columnHelper.accessor("grace_credits_used", {
            id: "grace_credits_used",
            header: () => I18n.t("submissions.grace_credits_used"),
            minSize: 100,
            filterFn: "equalsString",
            meta: {className: "number"},
          }),
        ]
      : []),
    columnHelper.accessor("marking_state", {
      id: "marking_state",
      header: () => I18n.t("activerecord.attributes.result.marking_state"),
      cell: ({getValue}) => markingStateLabel(getValue()),
      minSize: 70,
      filterFn: "equalsString",
      meta: {
        filterVariant: "select",
        filterOptions: Object.keys(MARKING_STATE_LABEL_KEYS).map(markingState => ({
          value: markingState,
          text: markingStateLabel(markingState),
        })),
      },
    }),
    columnHelper.accessor("final_grade", {
      id: "final_grade",
      header: () => I18n.t("results.total_mark"),
      cell: ({row}) => {
        const value =
          row.original.final_grade === undefined
            ? "-"
            : Math.round(row.original.final_grade * 100) / 100;
        const max_mark = Math.round(row.original.max_mark * 100) / 100;
        return value + " / " + max_mark;
      },
      meta: {className: "number"},
      minSize: 80,
      enableColumnFilter: false,
      sortDescFirst: true,
    }),
    columnHelper.accessor("tags", {
      id: "tags",
      header: () => I18n.t("activerecord.models.tag.other"),
      cell: ({row}) => (
        <ul className="tag-list">
          {row.original.tags.map(tag => (
            <li key={`${row.original._id}-${tag}`} className="tag-element">
              {tag}
            </li>
          ))}
        </ul>
      ),
      minSize: 80,
      enableSorting: false,
      filterFn: (row, columnId, filterValue) => {
        if (filterValue) {
          return row.original.tags.some(tag => tag.includes(filterValue));
        } else {
          return true;
        }
      },
    }),
  ];

  // Highlights submissions that have been collected
  getRowClassName = row => {
    const marking_state = row.original.marking_state;
    if (
      marking_state === undefined ||
      marking_state === "not_collected" ||
      marking_state === "before_due_date"
    ) {
      return undefined;
    }
    return "-success";
  };

  // Submission table actions
  collectSubmissions = (
    override,
    collect_current,
    apply_late_penalty,
    retain_existing_grading,
    assign_zero_to_empty
  ) => {
    this.setState({showCollectSubmissionsModal: false});
    $.post({
      url: Routes.collect_submissions_course_assignment_submissions_path(
        this.props.course_id,
        this.props.assignment_id
      ),
      data: {
        groupings: this.getSelectedRows(),
        override: override,
        collect_current: collect_current,
        apply_late_penalty: apply_late_penalty,
        retain_existing_grading: retain_existing_grading,
        assign_zero_to_empty: assign_zero_to_empty,
      },
    });
  };

  uncollectAllSubmissions = () => {
    if (!window.confirm(I18n.t("submissions.collect.undo_results_loss_warning"))) {
      return;
    }

    $.get({
      url: Routes.uncollect_all_submissions_course_assignment_submissions_path(
        this.props.course_id,
        this.props.assignment_id
      ),
      data: {groupings: this.getSelectedRows()},
    });
  };

  setMarkingStates = marking_state => {
    $.post({
      url: Routes.set_result_marking_state_course_assignment_submissions_path(
        this.props.course_id,
        this.props.assignment_id
      ),
      data: {
        groupings: this.getSelectedRows(),
        marking_state: marking_state,
      },
    }).then(this.fetchData);
  };

  prepareGroupingFiles = print => {
    if (window.confirm(I18n.t("submissions.marking_incomplete_warning"))) {
      $.post({
        url: Routes.zip_groupings_files_course_assignment_submissions_url(
          this.props.course_id,
          this.props.assignment_id
        ),
        data: {
          groupings: this.getSelectedRows(),
          print: print,
        },
      });
    }
  };

  runTests = () => {
    $.post({
      url: Routes.run_tests_course_assignment_submissions_path(
        this.props.course_id,
        this.props.assignment_id
      ),
      data: {groupings: this.getSelectedRows()},
    });
  };

  toggleRelease = released => {
    this.setState({loading: true}, () => {
      $.post({
        url: Routes.update_submissions_course_assignment_submissions_path(
          this.props.course_id,
          this.props.assignment_id
        ),
        data: {
          release_results: released,
          groupings: this.getSelectedRows(),
        },
      })
        .then(this.fetchData)
        .catch(this.fetchData);
    });
  };

  refreshViewTokens = (updated_tokens, after_function) => {
    this.setState(prevState => {
      prevState.groupings.forEach(row => {
        if (updated_tokens[row.result_id]) {
          row["result_view_token"] = updated_tokens[row.result_id];
        }
      });
      return prevState;
    }, after_function);
  };

  refreshViewTokenExpiry = (updated_tokens, after_function) => {
    this.setState(prevState => {
      prevState.groupings.forEach(row => {
        if (updated_tokens[row.result_id] !== undefined) {
          row["result_view_token_expiry"] = updated_tokens[row.result_id];
        }
      });
      return prevState;
    }, after_function);
  };

  createChannelSubscriptions = () => {
    // Subscribe to submission collection job status
    consumer.subscriptions.create(
      {channel: "CollectSubmissionsChannel", course_id: this.props.course_id},
      {
        connected: () => {},
        disconnected: () => {},
        received: data => {
          // Called when there's incoming data on the websocket for this channel
          if (data["status"] != null) {
            let message_data = generateMessage(data);
            renderFlashMessages(message_data);
          }
          if (data["update_table"] != null) {
            this.fetchData();
          }
        },
      }
    );

    // Subscribe to autotest runs job status
    consumer.subscriptions.create(
      {
        channel: "TestRunsChannel",
        course_id: this.props.course_id,
        assignment_id: this.props.assignment_id,
      },
      {
        connected: () => {},
        disconnected: () => {},
        received: data => {
          // Called when there's incoming data on the websocket for this channel
          if (data["status"] != null) {
            let message_data = generateMessage(data);
            renderFlashMessages(message_data);
          }
          if (
            data["update_table"] !== undefined &&
            data["assignment_ids"] !== undefined &&
            data["assignment_ids"].includes(this.props.assignment_id)
          ) {
            this.fetchData();
          }
        },
      }
    );
  };

  toggleShowInactiveGroups = showInactiveGroups => {
    this.setState(state => ({
      showInactiveGroups,
      filtered: this.visibilityFilters(
        state.filtered,
        showInactiveGroups,
        state.showAssignedSubmissionsOnly
      ),
    }));
  };

  toggleShowAssignedSubmissionsOnly = showAssignedSubmissionsOnly => {
    this.setState(state => ({
      showAssignedSubmissionsOnly,
      filtered: this.visibilityFilters(
        state.filtered,
        state.showInactiveGroups,
        showAssignedSubmissionsOnly
      ),
    }));
  };

  render() {
    const {loading} = this.state;
    const selection = this.getSelectedRows();

    return (
      <div>
        <SubmissionsActionBox
          ref={r => (this.actionBox = r)}
          disabled={selection.length === 0}
          can_collect={this.props.can_collect}
          assignment_id={this.props.assignment_id}
          can_run_tests={this.props.can_run_tests}
          collectSubmissions={() => {
            this.setState({showCollectSubmissionsModal: true});
          }}
          printGroupingFiles={() => this.prepareGroupingFiles(true)}
          downloadGroupingFiles={() => this.prepareGroupingFiles(false)}
          showReleaseUrls={() => this.setState({showReleaseUrlsModal: true})}
          selection={selection}
          runTests={this.runTests}
          releaseMarks={() => this.toggleRelease(true)}
          unreleaseMarks={() => this.toggleRelease(false)}
          completeResults={() => this.setMarkingStates("complete")}
          incompleteResults={() => this.setMarkingStates("incomplete")}
          authenticity_token={this.props.authenticity_token}
          release_with_urls={this.props.release_with_urls}
          inactiveGroupsCount={this.state.inactiveGroupsCount}
          assignedSubmissionsCount={this.state.assignedSubmissionsCount}
          canViewAssignedSubmissionsOnly={this.props.can_view_assigned_submissions_only}
          showInactiveGroups={this.state.showInactiveGroups}
          showAssignedSubmissionsOnly={this.state.showAssignedSubmissionsOnly}
          updateShowInactiveGroups={this.toggleShowInactiveGroups}
          updateShowAssignedSubmissionsOnly={this.toggleShowAssignedSubmissionsOnly}
        />
        <Table
          label={I18n.t("activerecord.models.submission.other")}
          data={this.state.groupings}
          columns={this.state.columns}
          initialState={{
            sorting: [{id: "group_name", desc: false}],
            columnVisibility: {inactive: false, assigned: false},
          }}
          columnFilters={this.state.filtered}
          onColumnFiltersChange={this.onFilteredChange}
          enableRowSelection={true}
          rowSelection={this.state.rowSelection}
          onRowSelectionChange={this.onRowSelectionChange}
          getRowId={row => row._id}
          getRowClassName={this.getRowClassName}
          loading={loading}
        />
        <CollectSubmissionsModal
          isOpen={this.state.showCollectSubmissionsModal}
          isScannedExam={this.props.is_scanned_exam}
          onRequestClose={() => {
            this.setState({showCollectSubmissionsModal: false});
          }}
          onSubmit={this.collectSubmissions}
        />
        <ReleaseUrlsModal
          isOpen={this.state.showReleaseUrlsModal}
          data={this.state.groupings.filter(
            g => selection.includes(g._id) && !!g.result_view_token
          )}
          groupNameWithMembers={row => groupNameWithMembers(row.value, row.original.members)}
          groupNameFilter={this.groupNameFilter}
          course_id={this.props.course_id}
          assignment_id={this.props.assignment_id}
          refreshViewTokens={this.refreshViewTokens}
          refreshViewTokenExpiry={this.refreshViewTokenExpiry}
          onRequestClose={() => {
            this.setState({showReleaseUrlsModal: false});
          }}
        />
      </div>
    );
  }
}

SubmissionTable.defaultProps = {
  can_collect: false,
  is_timed: false,
  can_run_tests: false,
  can_view_assigned_submissions_only: false,
  initial_show_assigned_submissions_only: false,
};

class SubmissionsActionBox extends React.Component {
  constructor(props) {
    super(props);
    this.state = {
      button_disabled: false,
    };
  }

  render = () => {
    let displayInactiveGroupsCheckbox,
      displayAssignedSubmissionsCheckbox,
      completeButton,
      incompleteButton,
      collectButton,
      runTestsButton,
      releaseMarksButton,
      unreleaseMarksButton,
      showReleaseUrlsButton;

    let displayInactiveGroupsTooltip = "";
    let displayAssignedSubmissionsTooltip = "";

    if (this.props.inactiveGroupsCount !== null) {
      displayInactiveGroupsTooltip = `${I18n.t("activerecord.attributes.grouping.inactive_groups", {
        count: this.props.inactiveGroupsCount,
      })}`;
    }
    if (this.props.assignedSubmissionsCount !== null) {
      displayAssignedSubmissionsTooltip = `${I18n.t("submissions.groups.assigned_submissions", {
        count: this.props.assignedSubmissionsCount,
      })}`;
    }

    displayInactiveGroupsCheckbox = (
      <>
        <input
          id="show_inactive_groups"
          name="show_inactive_groups"
          type="checkbox"
          checked={this.props.showInactiveGroups}
          onChange={e => this.props.updateShowInactiveGroups(e.target.checked)}
          className={"hide-user-checkbox"}
          data-testid={"show_inactive_groups"}
        />
        <label
          title={displayInactiveGroupsTooltip}
          htmlFor="show_inactive_groups"
          data-testid={"show_inactive_groups_tooltip"}
        >
          {I18n.t("submissions.groups.display_inactive")}
        </label>
      </>
    );

    if (this.props.canViewAssignedSubmissionsOnly) {
      displayAssignedSubmissionsCheckbox = (
        <>
          <input
            id="show_assigned_submissions_only"
            name="show_assigned_submissions_only"
            type="checkbox"
            checked={this.props.showAssignedSubmissionsOnly}
            onChange={e => this.props.updateShowAssignedSubmissionsOnly(e.target.checked)}
            className={"hide-user-checkbox"}
            data-testid={"show_assigned_submissions_only"}
          />
          <label
            title={displayAssignedSubmissionsTooltip}
            htmlFor="show_assigned_submissions_only"
            data-testid={"show_assigned_submissions_only_tooltip"}
          >
            {I18n.t("submissions.groups.display_assigned_only")}
          </label>
        </>
      );
    }

    completeButton = (
      <button
        onClick={this.props.completeResults}
        disabled={this.props.disabled}
        title={I18n.t("results.set_to_complete")}
      >
        <FontAwesomeIcon icon="fa-solid fa-circle-check" />
        <span className="button-text">{I18n.t("results.set_to_complete")}</span>
      </button>
    );

    incompleteButton = (
      <button
        onClick={this.props.incompleteResults}
        disabled={this.props.disabled}
        title={I18n.t("results.set_to_incomplete")}
      >
        <FontAwesomeIcon icon="fa-solid fa-pen" />
        <span className="button-text">{I18n.t("results.set_to_incomplete")}</span>
      </button>
    );
    if (this.props.can_collect) {
      collectButton = (
        <button
          onClick={this.props.collectSubmissions}
          disabled={this.props.disabled}
          title={I18n.t("submissions.collect.submit")}
        >
          <FontAwesomeIcon icon="fa-solid fa-file-import" />
          <span className="button-text">{I18n.t("submissions.collect.submit")}</span>
        </button>
      );

      releaseMarksButton = (
        <button
          disabled={this.props.disabled}
          onClick={this.props.releaseMarks}
          title={I18n.t("submissions.release_marks")}
        >
          <FontAwesomeIcon icon="fa-solid fa-envelope-circle-check" />
          <span className="button-text">{I18n.t("submissions.release_marks")}</span>
        </button>
      );
      unreleaseMarksButton = (
        <button
          disabled={this.props.disabled}
          onClick={this.props.unreleaseMarks}
          title={I18n.t("submissions.unrelease_marks")}
        >
          <span className="fa-layers">
            <FontAwesomeIcon
              icon="fa-solid fa-envelope-circle-check"
              color={document.documentElement.style.getPropertyValue("--disabled_text")}
            />
            <FontAwesomeIcon icon="fa-solid fa-slash" />
          </span>
          <span className="button-text">{I18n.t("submissions.unrelease_marks")}</span>
        </button>
      );
      if (this.props.release_with_urls) {
        showReleaseUrlsButton = (
          <button
            onClick={this.props.showReleaseUrls}
            disabled={this.props.disabled}
            title={I18n.t("submissions.show_release_tokens")}
          >
            <FontAwesomeIcon icon="fa-solid fa-link" />
            <span className="button-text">{I18n.t("submissions.show_release_tokens")}</span>
          </button>
        );
      }
    }
    if (this.props.can_run_tests) {
      runTestsButton = (
        <button
          onClick={this.props.runTests}
          disabled={this.props.disabled}
          title={I18n.t("submissions.run_tests")}
        >
          <FontAwesomeIcon icon="fa-solid fa-rocket" />
          <span className="button-text">{I18n.t("submissions.run_tests")}</span>
        </button>
      );
    }

    let downloadGroupingFilesButton = (
      <button
        onClick={this.props.downloadGroupingFiles}
        disabled={this.props.disabled}
        title={I18n.t("download_the", {item: I18n.t("activerecord.models.submission.other")})}
      >
        <FontAwesomeIcon icon="fa-solid fa-download" />
        <span className="button-text">
          {I18n.t("download_the", {item: I18n.t("activerecord.models.submission.other")})}
        </span>
      </button>
    );

    let printGroupingFilesButton = (
      <button
        onClick={this.props.printGroupingFiles}
        disabled={this.props.disabled}
        title={I18n.t("print_the", {item: I18n.t("activerecord.models.submission.other")})}
      >
        <FontAwesomeIcon icon="fa-solid fa-print" />
        <span className="button-text">
          {I18n.t("print_the", {item: I18n.t("activerecord.models.submission.other")})}
        </span>
      </button>
    );

    return (
      <div className="rt-action-box">
        {displayInactiveGroupsCheckbox}
        {displayAssignedSubmissionsCheckbox}
        {completeButton}
        {incompleteButton}
        {collectButton}
        {downloadGroupingFilesButton}
        {printGroupingFilesButton}
        {runTestsButton}
        {releaseMarksButton}
        {unreleaseMarksButton}
        {showReleaseUrlsButton}
      </div>
    );
  };
}

export function makeSubmissionTable(elem, props) {
  const root = createRoot(elem);
  const component = React.createRef();
  root.render(<SubmissionTable {...props} ref={component} />);
  return component;
}

function generateMessage(status_data) {
  let message_data = {};
  switch (status_data["status"]) {
    case "failed":
      if (!status_data["exception"] || !status_data["exception"]["message"]) {
        message_data["error"] = I18n.t("job.status.failed.no_message");
      } else {
        message_data["error"] = I18n.t("job.status.failed.message", {
          error: status_data["exception"]["message"],
        });
      }
      break;
    case "completed":
      if (status_data["job_class"] === "AutotestRunJob") {
        message_data["success"] = I18n.t("automated_tests.autotest_run_job.status.completed");
      } else if (status_data["job_class"] === "AutotestResultsJob") {
        message_data["success"] = I18n.t("automated_tests.autotest_results_job.status.completed");
      } else {
        message_data["success"] = I18n.t("job.status.completed");
      }
      break;
    case "queued":
      message_data["notice"] = I18n.t("job.status.queued");
      break;
    case "service_unavailable":
      message_data["notice"] = status_data["exception"]["message"];
      break;
    default:
      if (status_data["job_class"] === "SubmissionsJob") {
        let progress = status_data["progress"];
        let total = status_data["total"];
        message_data["notice"] = I18n.t("submissions.collect.status.in_progress", {
          progress,
          total,
        });
      } else {
        message_data["notice"] = I18n.t("job.status.in_progress", {progress, total});
      }
  }
  if (status_data["warning_message"]) {
    message_data["warning"] = status_data["warning_message"];
  }
  return message_data;
}

export {SubmissionTable};
