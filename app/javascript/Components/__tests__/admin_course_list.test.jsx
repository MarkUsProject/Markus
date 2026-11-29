import {render, screen, within} from "@testing-library/react";
import "@testing-library/jest-dom";
import userEvent from "@testing-library/user-event";
import {AdminCourseList} from "../admin_course_list";

beforeAll(() => {
  global.Routes = {
    admin_courses_path: jest.fn(() => "/admin/courses"),
    edit_admin_course_path: jest.fn(id => `/admin/courses/${id}/edit`),
    course_path: jest.fn(id => `/courses/${id}`),
  };
  global.I18n = {
    t: jest.fn(key => {
      const translations = {
        "activerecord.models.course.other": "Courses",
        "activerecord.attributes.course.name": "Name",
        "activerecord.attributes.course.display_name": "Display Name",
        "activerecord.attributes.course.start_at": "Start Date",
        "activerecord.attributes.course.end_at": "End Date",
        "activerecord.attributes.course.is_hidden": "Visibility",
        "courses.hidden": "Hidden",
        "courses.visible": "Visible",
        "courses.go_to_course": "Go to course",
        not_applicable: "N/A",
        actions: "Actions",
        edit: "Edit",
        all: "All",
        table: {no_data: "No data"},
      };
      return translations[key] || key;
    }),
    l: jest.fn((_format, value) => value),
  };
});

beforeEach(() => {
  global.fetch = jest.fn().mockResolvedValue({
    ok: true,
    json: async () => [
      {
        id: 1,
        name: "Course B",
        display_name: "Beta",
        is_hidden: true,
        start_at: "2026-09-01T00:00:00Z",
        end_at: "2026-12-15T00:00:00Z",
      },
      {
        id: 2,
        name: "Course A",
        display_name: "Alpha",
        is_hidden: false,
        start_at: null,
        end_at: null,
      },
    ],
  });
});

afterEach(() => {
  jest.clearAllMocks();
});

describe("AdminCourseList", () => {
  it("shows start and end date columns", async () => {
    render(<AdminCourseList />);

    await screen.findByText("Course A");
    expect(screen.getByText("Start Date")).toBeInTheDocument();
    expect(screen.getByText("End Date")).toBeInTheDocument();
    expect(screen.getAllByText("N/A")).toHaveLength(2);
  });

  it("sorts courses by name", async () => {
    const {container} = render(<AdminCourseList />);

    await screen.findByText("Course A");
    const rows = container.querySelectorAll(".rt-tbody .rt-tr");
    expect(within(rows[0]).getByText("Course A")).toBeInTheDocument();
    expect(within(rows[1]).getByText("Course B")).toBeInTheDocument();
  });

  it("sorts courses by start date", async () => {
    const user = userEvent.setup();
    const {container} = render(<AdminCourseList />);

    await screen.findByText("Course A");
    const startDateHeader = screen.getByRole("button", {name: "Start Date"});
    await user.click(startDateHeader);
    expect(startDateHeader.closest('[role="columnheader"]')).toHaveAttribute(
      "aria-sort",
      "ascending"
    );

    await user.click(startDateHeader);
    const rows = container.querySelectorAll(".rt-tbody .rt-tr");
    expect(within(rows[0]).getByText("Course B")).toBeInTheDocument();
    expect(within(rows[1]).getByText("Course A")).toBeInTheDocument();
  });

  it("sorts courses by end date", async () => {
    const user = userEvent.setup();
    const {container} = render(<AdminCourseList />);

    await screen.findByText("Course A");
    const endDateHeader = screen.getByRole("button", {name: "End Date"});
    await user.click(endDateHeader);
    expect(endDateHeader.closest('[role="columnheader"]')).toHaveAttribute(
      "aria-sort",
      "ascending"
    );

    await user.click(endDateHeader);
    const rows = container.querySelectorAll(".rt-tbody .rt-tr");
    expect(within(rows[0]).getByText("Course B")).toBeInTheDocument();
    expect(within(rows[1]).getByText("Course A")).toBeInTheDocument();
  });

  it("filters to hidden courses", async () => {
    const user = userEvent.setup();
    render(<AdminCourseList />);
    await screen.findByText("Course A");

    const visibilityFilter = screen.getByRole("combobox");
    expect(within(visibilityFilter).getByRole("option", {name: "Hidden (1)"})).toBeInTheDocument();
    expect(within(visibilityFilter).getByRole("option", {name: "Visible (1)"})).toBeInTheDocument();
    await user.selectOptions(visibilityFilter, "Hidden (1)");

    expect(screen.getByText("Course B")).toBeInTheDocument();
    expect(screen.queryByText("Course A")).not.toBeInTheDocument();
  });

  it("filters to visible courses", async () => {
    const user = userEvent.setup();
    render(<AdminCourseList />);
    await screen.findByText("Course A");

    const visibilityFilter = screen.getByRole("combobox");
    await user.selectOptions(visibilityFilter, "Visible (1)");

    expect(screen.getByText("Course A")).toBeInTheDocument();
    expect(screen.queryByText("Course B")).not.toBeInTheDocument();
  });
});
