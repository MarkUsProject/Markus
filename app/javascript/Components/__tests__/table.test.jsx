import {act, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import {expect, describe, it, beforeEach, jest} from "@jest/globals";

import {defaultSearchPlaceholderText} from "../table/search_filter";
import {defaultNoDataText} from "../table/table";
import Table from "../table/table";

function mockColumns() {
  return [
    {accessorKey: "col1", header: "col1", enableColumnFilter: true},
    {accessorKey: "col2", header: "col2", enableColumnFilter: true},
    {
      accessorKey: "col3",
      header: "col3",
      enableColumnFilter: true,
      meta: {filterVariant: "select"},
    },
  ];
}

function mockData() {
  return [
    {col1: "a", col2: "pqrs", col3: "David"},
    {col1: "ab", col2: "pqr", col3: "David"},
    {col1: "abc", col2: "pq", col3: "David"},
    {col1: "abcd", col2: "p", col3: "Ivan"},
  ];
}

function renderTableWithMockData(tableProps = {}) {
  return renderTable(mockColumns(), mockData(), null, tableProps);
}

function renderTableWithoutData() {
  return renderTable(mockColumns(), [], null);
}

function renderTableWithoutDataCustomText() {
  const customNoDataText = "custom no data text";
  const result = renderTable(mockColumns(), [], customNoDataText);
  return {...result, noDataText: customNoDataText};
}

function renderTable(columns, data, noDataText, tableProps = {}) {
  const {container, rerender} = render(
    <Table
      columns={columns}
      data={data}
      {...(noDataText != null && {noDataText})}
      {...tableProps}
    />
  );
  return {
    table: container,
    columns: columns,
    data: data,
    rerender: rerender,
    tableProps: tableProps,
  };
}

function expectTextInDocument(text) {
  screen.getAllByText(text).forEach(element => expect(element).toBeInTheDocument());
}

function expectTextNotInDocument(text) {
  expect(screen.queryByText(text)).toBeNull();
}

function expectColumnsInDocument(columns) {
  columns.forEach(({header}) => expectTextInDocument(header));
}

function expectDataInDocument(data, columns) {
  columns.forEach(({header}) => {
    data.forEach(row => {
      expectTextInDocument(row[header]);
    });
  });
}

function expectDataNotInDocument(data, columns) {
  columns.forEach(({header}) => {
    data.forEach(row => {
      expectTextNotInDocument(row[header]);
    });
  });
}

function expectRowsInTableInOrder(table, columns, rows) {
  const tableRows = table.querySelectorAll(".rt-tbody .rt-tr");

  expect(tableRows).toHaveLength(rows.length);

  columns.forEach(({header}) => {
    tableRows.forEach((tableRow, index) => {
      const rowCell = rows[index][header];

      expect(within(tableRow).getByText(rowCell)).toBeInTheDocument();
    });
  });
}

function expectClassesInDocument(classes) {
  classes.forEach(klass => expect(document.querySelector(klass)).toBeInTheDocument());
}

function expectNoDataComponentInDocument(table) {
  expect(noDataComponent(table)).toBeInTheDocument();
}

function expectNoDataComponentNotInDocument(table) {
  expect(noDataComponent(table)).toBeNull();
}

function expectNoDataComponentHasText(table, text) {
  expect(noDataComponent(table)).toHaveTextContent(text);
}

function expectSearchInputCount(count) {
  expect(searchInputs()).toHaveLength(count);
}

function noDataComponent(table) {
  return table.querySelector(".rt-no-data");
}

function searchInputs() {
  return screen.getAllByPlaceholderText(defaultSearchPlaceholderText());
}

async function clickHeader(headerText) {
  await user.click(screen.getByText(headerText));
}

function sortDataByKey(data, key, reverse) {
  data.sort((a, b) => a[key].localeCompare(b[key]));

  if (reverse) data.reverse();
}

let user;

describe("tests for the table component", () => {
  beforeEach(() => {
    user = userEvent.setup();
  });

  describe("rendering of data and columns", () => {
    it("has all columns", () => {
      const {columns} = renderTableWithMockData();

      expectColumnsInDocument(columns);
    });

    it("has all data", () => {
      const {columns, data} = renderTableWithMockData();

      expectDataInDocument(data, columns);
    });

    it("has expected css classes", () => {
      renderTableWithMockData();

      expectClassesInDocument([
        ".Table.-highlight",
        ".rt-table",
        ".rt-thead.-header",
        ".rt-thead.-filters",
        ".rt-tbody",
      ]);
    });

    it("has all data in order", () => {
      const {table, columns, data} = renderTableWithMockData();

      expectRowsInTableInOrder(table, columns, data);
    });

    it("is named by its label", () => {
      renderTableWithMockData({label: "Groups"});

      expect(screen.getByRole("grid", {name: "Groups"})).toBeInTheDocument();
    });

    it("adds the class name given by getRowClassName to each row", () => {
      const {table} = renderTableWithMockData({
        getRowClassName: row => (row.original.col3 === "Ivan" ? "-success" : undefined),
      });
      const tableRows = table.querySelectorAll(".rt-tbody .rt-tr");

      expect(tableRows[0]).not.toHaveClass("-success");
      expect(tableRows[3]).toHaveClass("rt-tr", "-success");
    });

    it("calls onRowClick with the row that was clicked", () => {
      const onRowClick = jest.fn();
      const {table} = renderTableWithMockData({onRowClick});
      fireEvent.click(table.querySelectorAll(".rt-tbody .rt-tr")[1]);

      expect(onRowClick).toHaveBeenCalledTimes(1);
      expect(onRowClick.mock.calls[0][0].original).toEqual(mockData()[1]);
    });

    describe("with sub rows", () => {
      const treeData = () => [
        {col1: "parent", col2: "", col3: "", children: [{col1: "child", col2: "", col3: ""}]},
      ];
      const renderTree = (tableProps = {}) =>
        render(
          <Table
            columns={mockColumns()}
            data={treeData()}
            getRowId={row => row.col1}
            getSubRows={row => row.children}
            {...tableProps}
          />
        );

      it("shows a row's sub rows only when the row is expanded", () => {
        const {rerender} = renderTree({expanded: {}, onExpandedChange: jest.fn()});
        expect(screen.queryByText("child")).not.toBeInTheDocument();

        rerender(
          <Table
            columns={mockColumns()}
            data={treeData()}
            getRowId={row => row.col1}
            getSubRows={row => row.children}
            expanded={{parent: true}}
            onExpandedChange={jest.fn()}
          />
        );
        expect(screen.getByText("child")).toBeInTheDocument();
      });

      it("keeps controlled expanded rows expanded when the data changes", async () => {
        const onExpandedChange = jest.fn();
        const {rerender} = renderTree({expanded: {parent: true}, onExpandedChange});
        // react-table does not reset expanded rows the first time the data changes, and resets
        // them in a microtask
        for (let i = 0; i < 2; i++) {
          rerender(
            <Table
              columns={mockColumns()}
              data={treeData()}
              getRowId={row => row.col1}
              getSubRows={row => row.children}
              expanded={{parent: true}}
              onExpandedChange={onExpandedChange}
            />
          );
          await act(async () => {});
        }

        expect(onExpandedChange).not.toHaveBeenCalled();
        expect(screen.getByText("child")).toBeInTheDocument();
      });
    });

    it("does not show row numbers by default", () => {
      const {table} = renderTableWithMockData();
      const tableElement = table.querySelector(".Table");

      expect(tableElement).not.toHaveClass("-show-row-numbers");
    });

    it("shows positional row numbers without adding a table column when enabled", () => {
      const {table} = renderTableWithMockData({showRowNumbers: true});
      const tableElement = table.querySelector(".Table");
      const header = table.querySelector(".rt-thead.-header");
      const tableRows = table.querySelectorAll(".rt-tbody .rt-tr");

      expect(tableElement).toHaveClass("-show-row-numbers");
      expect(table.querySelector(".rt-tbody").style.minWidth).toContain(
        "var(--row-number-gutter-width)"
      );
      expect(header.querySelectorAll(".rt-th")).toHaveLength(mockColumns().length);
      tableRows.forEach(tableRow => {
        expect(tableRow.querySelectorAll(".rt-td")).toHaveLength(mockColumns().length);
        expect(tableRow.querySelector(".rt-row-number")).not.toBeInTheDocument();
      });
    });
  });

  it("renders only nearby rows and preserves positional numbering when scrolling", () => {
    const rowHeight = 34;
    const offsetHeight = jest.spyOn(HTMLElement.prototype, "offsetHeight", "get");
    offsetHeight.mockReturnValue(rowHeight);
    const clientHeight = jest.spyOn(HTMLElement.prototype, "clientHeight", "get");
    clientHeight.mockReturnValue(340);

    try {
      const columns = [{accessorKey: "name", header: "Name"}];
      const data = Array.from({length: 1000}, (_, index) => ({name: `Student ${index + 1}`}));
      const {container, unmount} = render(<Table columns={columns} data={data} showRowNumbers />);

      expect(screen.getByRole("grid")).toHaveAttribute("aria-rowcount", "1002");
      expect(screen.getByText("Student 1")).toBeInTheDocument();
      expect(screen.queryByText("Student 501")).not.toBeInTheDocument();

      const body = container.querySelector(".rt-tbody");
      fireEvent.scroll(body, {target: {scrollTop: 500 * rowHeight}});

      expect(screen.queryByText("Student 1")).not.toBeInTheDocument();
      const row = screen.getByText("Student 501").closest('[role="row"]');
      expect(row).toHaveAttribute("data-row-number", "501");
      expect(row).toHaveAttribute("aria-rowindex", "503");
      expect(within(body).getAllByRole("row").length).toBeLessThan(30);
      unmount();
    } finally {
      clientHeight.mockRestore();
      offsetHeight.mockRestore();
    }
  });

  it("scrolls the row with id scrollToRowId into view when it is set", () => {
    const rowHeight = 34;
    const offsetHeight = jest.spyOn(HTMLElement.prototype, "offsetHeight", "get");
    offsetHeight.mockReturnValue(rowHeight);
    const clientHeight = jest.spyOn(HTMLElement.prototype, "clientHeight", "get");
    clientHeight.mockReturnValue(340);
    const scrollHeight = jest.spyOn(HTMLElement.prototype, "scrollHeight", "get");
    scrollHeight.mockReturnValue(1000 * rowHeight);
    HTMLElement.prototype.scrollTo = jest.fn();

    try {
      const columns = [{accessorKey: "name", header: "Name"}];
      const data = Array.from({length: 1000}, (_, index) => ({name: `Student ${index + 1}`}));
      const getRowId = row => row.name;
      const {container, rerender} = render(
        <Table columns={columns} data={data} getRowId={getRowId} />
      );
      expect(screen.queryByText("Student 501")).not.toBeInTheDocument();

      rerender(
        <Table columns={columns} data={data} getRowId={getRowId} scrollToRowId="Student 501" />
      );
      // jsdom does not scroll, so this scrolls the table to where it asked, as a browser would
      const [{top}] = HTMLElement.prototype.scrollTo.mock.lastCall;
      fireEvent.scroll(container.querySelector(".rt-tbody"), {target: {scrollTop: top}});
      expect(screen.getByText("Student 501")).toBeInTheDocument();
      expect(screen.queryByText("Student 1")).not.toBeInTheDocument();
    } finally {
      delete HTMLElement.prototype.scrollTo;
      scrollHeight.mockRestore();
      clientHeight.mockRestore();
      offsetHeight.mockRestore();
    }
  });

  describe("rendering of the no-data component when data is empty", () => {
    it("shows default no data message", () => {
      const {table} = renderTableWithoutData();

      expectNoDataComponentInDocument(table);
      expectNoDataComponentHasText(table, defaultNoDataText());
    });

    it("show custom no data message", () => {
      const {table, noDataText} = renderTableWithoutDataCustomText();

      expectNoDataComponentInDocument(table);
      expectNoDataComponentHasText(table, noDataText);
    });

    it("does not show no data message when data exists", () => {
      const {table} = renderTableWithMockData();

      expectNoDataComponentNotInDocument(table);
    });

    it("shows the no data message in a row of the table", () => {
      renderTableWithoutData();

      const grid = screen.getByRole("grid");
      expect(within(grid).getByRole("gridcell")).toHaveTextContent(defaultNoDataText());
      expect(grid).toHaveAttribute("aria-rowcount", "3");
    });
  });

  describe("loading and status messages", () => {
    it("marks the rows as busy and shows the spinner outside the grid while rows reload", () => {
      renderTable(mockColumns(), mockData(), null, {loading: true});

      const grid = screen.getByRole("grid");
      expect(grid).toHaveAttribute("aria-busy", "true");
      expect(within(grid).queryByRole("progressbar")).not.toBeInTheDocument();
      expect(screen.getByRole("progressbar", {name: I18n.t("working")})).toBeInTheDocument();
    });

    it("shows a labelled spinner in the row of an empty table while it loads", () => {
      renderTable(mockColumns(), [], null, {loading: true});

      const grid = screen.getByRole("grid");
      expect(grid).not.toHaveAttribute("aria-busy");
      expect(
        within(within(grid).getByRole("gridcell")).getByRole("progressbar", {
          name: I18n.t("working"),
        })
      ).toBeInTheDocument();
    });

    it("is not busy when it is not loading", () => {
      renderTableWithMockData();

      expect(screen.getByRole("grid")).not.toHaveAttribute("aria-busy");
    });

    it("does not announce the first load", () => {
      jest.useFakeTimers();
      try {
        const {rerender} = render(<Table columns={mockColumns()} data={[]} loading={true} />);
        rerender(<Table columns={mockColumns()} data={mockData()} loading={false} />);
        act(() => jest.runAllTimers());

        expect(screen.getByRole("status")).toBeEmptyDOMElement();
      } finally {
        jest.useRealTimers();
      }
    });

    it("announces the number of matching rows after filtering", async () => {
      renderTableWithMockData();

      await user.type(searchInputs()[0], "abc");

      await waitFor(() =>
        expect(screen.getByRole("status")).toHaveTextContent(I18n.t("table.row_count", {count: 2}))
      );
    });

    it("announces the count again when a filter change keeps the same number of rows", async () => {
      renderTableWithMockData();
      const inputs = searchInputs();

      await user.type(inputs[0], "abc");
      await waitFor(() =>
        expect(screen.getByRole("status")).toHaveTextContent(I18n.t("table.row_count", {count: 2}))
      );

      await user.clear(inputs[0]);
      await user.type(inputs[1], "pqr");
      expect(screen.getByRole("status")).toBeEmptyDOMElement();
      await waitFor(() =>
        expect(screen.getByRole("status")).toHaveTextContent(I18n.t("table.row_count", {count: 2}))
      );
    });

    it("counts groups rather than the rows inside them", async () => {
      renderTableWithMockData({initialState: {grouping: ["col3"]}});

      await user.type(searchInputs()[1], "pq");

      await waitFor(() =>
        expect(screen.getByRole("status")).toHaveTextContent(I18n.t("table.row_count", {count: 1}))
      );
    });

    it("announces loading and the number of rows when the table reloads", async () => {
      const {rerender, columns, data} = renderTableWithMockData();

      rerender(<Table columns={columns} data={data} loading={true} />);
      expect(screen.getByRole("status")).toHaveTextContent(I18n.t("working"));

      rerender(<Table columns={columns} data={data} loading={false} />);
      await waitFor(() =>
        expect(screen.getByRole("status")).toHaveTextContent(
          I18n.t("table.row_count", {count: data.length})
        )
      );
    });

    it("starts its messages with its label", async () => {
      const label = "Groups";
      const {rerender, columns, data} = renderTableWithMockData({label});

      rerender(<Table columns={columns} data={data} label={label} loading={true} />);
      expect(screen.getByRole("status")).toHaveTextContent(
        I18n.t("table.status_with_label", {label, status: I18n.t("working")})
      );

      rerender(<Table columns={columns} data={data} label={label} loading={false} />);
      await waitFor(() =>
        expect(screen.getByRole("status")).toHaveTextContent(
          I18n.t("table.status_with_label", {
            label,
            status: I18n.t("table.row_count", {count: data.length}),
          })
        )
      );
    });
  });

  describe("sorting", () => {
    it("toggles between sort orders when the header is clicked", async () => {
      const {table, columns, data} = renderTableWithMockData();

      const header = columns[0].header;
      for (const reverse of [false, true, false]) {
        await clickHeader(header);
        sortDataByKey(data, header, reverse);
        expectRowsInTableInOrder(table, columns, data);
      }
    });

    it("does not change order when clicking a column with disabled sorting", async () => {
      const data = mockData();
      const columns = mockColumns();
      columns[0].enableSorting = false;

      const {table} = renderTable(columns, data);

      const header = columns[0].header;
      for (let i = 0; i < 3; i++) {
        await clickHeader(header);
        expectRowsInTableInOrder(table, columns, data);
      }
    });

    it("sorts row contents without adding a row-number column", async () => {
      const {table, columns, data} = renderTableWithMockData({showRowNumbers: true});

      await clickHeader(columns[0].header);
      await clickHeader(columns[0].header);

      const tableRows = table.querySelectorAll(".rt-tbody .rt-tr");
      expect(within(tableRows[0]).getByText(data[data.length - 1].col1)).toBeInTheDocument();
      tableRows.forEach(tableRow =>
        expect(tableRow.querySelectorAll(".rt-td")).toHaveLength(columns.length)
      );
    });

    it("renders sortable column headers as buttons", () => {
      const columns = [...mockColumns(), {id: "actions", header: "Actions", cell: () => null}];
      columns[0].enableSorting = false;
      renderTable(columns, mockData());

      expect(screen.queryByRole("button", {name: columns[0].header})).not.toBeInTheDocument();
      expect(screen.getByRole("button", {name: columns[1].header})).toBeInTheDocument();
      // A display column has no accessor, so it can't be sorted
      expect(screen.queryByRole("button", {name: "Actions"})).not.toBeInTheDocument();
      expect(screen.getByRole("columnheader", {name: "Actions"})).not.toHaveClass(
        "-cursor-pointer"
      );
    });

    it("sorts with the keyboard", async () => {
      const {table, columns, data} = renderTableWithMockData();
      const header = columns[1].header;

      await user.tab();
      await user.tab();
      expect(screen.getByRole("button", {name: header})).toHaveFocus();
      await user.keyboard("{Enter}");
      sortDataByKey(data, header, false);
      expectRowsInTableInOrder(table, columns, data);

      await user.keyboard(" ");
      sortDataByKey(data, header, true);
      expectRowsInTableInOrder(table, columns, data);
    });

    it("sets aria-sort on the header of the sorted column", async () => {
      const {columns} = renderTableWithMockData();
      const header = columns[0].header;
      const columnHeader = screen.getByRole("columnheader", {name: header});

      expect(columnHeader).not.toHaveAttribute("aria-sort");
      await clickHeader(header);
      expect(columnHeader).toHaveAttribute("aria-sort", "ascending");
      await clickHeader(header);
      expect(columnHeader).toHaveAttribute("aria-sort", "descending");
    });

    it("sets aria-sort only on the primary column when sorting by several columns", async () => {
      const {columns} = renderTableWithMockData();

      await clickHeader(columns[0].header);
      await user.keyboard("{Shift>}");
      await clickHeader(columns[1].header);
      await user.keyboard("{/Shift}");

      const secondHeader = screen.getByRole("columnheader", {name: columns[1].header});
      expect(screen.getByRole("columnheader", {name: columns[0].header})).toHaveAttribute(
        "aria-sort",
        "ascending"
      );
      expect(secondHeader).toHaveClass("-sort-asc");
      expect(secondHeader).not.toHaveAttribute("aria-sort");
    });

    it("sorts by the initial sorting state", () => {
      const {table, columns, data} = renderTableWithMockData({
        initialState: {sorting: [{id: "col2", desc: false}]},
      });

      sortDataByKey(data, columns[1].header, false);
      expectRowsInTableInOrder(table, columns, data);
    });

    it("sorts by the sorting passed to it", () => {
      const {table, columns, data} = renderTableWithMockData({
        sorting: [{id: "col2", desc: true}],
        onSortingChange: jest.fn(),
      });

      sortDataByKey(data, columns[1].header, true);
      expectRowsInTableInOrder(table, columns, data);
    });

    it("calls onSortingChange instead of sorting itself when the sorting is passed to it", async () => {
      const onSortingChange = jest.fn();
      const {table, columns, data} = renderTableWithMockData({sorting: [], onSortingChange});

      await clickHeader(columns[1].header);
      expect(onSortingChange).toHaveBeenCalledTimes(1);
      expectRowsInTableInOrder(table, columns, data);
    });
  });

  describe("expandable rows", () => {
    function renderExpandableTable() {
      return renderTableWithMockData({
        getRowCanExpand: () => true,
        renderSubComponent: ({row}) => <p>{`Details for ${row.original.col1}`}</p>,
      });
    }

    it("renders a collapsed expand button for each row", () => {
      renderExpandableTable();

      const buttons = screen.getAllByRole("button", {name: I18n.t("table.show_details")});
      expect(buttons).toHaveLength(mockData().length);
      buttons.forEach(button => expect(button).toHaveAttribute("aria-expanded", "false"));
    });

    it("expands and collapses a row with the keyboard", async () => {
      renderExpandableTable();

      screen.getAllByRole("button", {name: I18n.t("table.show_details")})[0].focus();
      await user.keyboard("{Enter}");
      const button = screen.getByRole("button", {name: I18n.t("table.hide_details")});
      expect(button).toHaveFocus();
      expect(button).toHaveAttribute("aria-expanded", "true");
      expect(screen.getByText("Details for a")).toBeInTheDocument();

      await user.keyboard(" ");
      expect(button).toHaveAttribute("aria-expanded", "false");
      expect(screen.queryByText("Details for a")).not.toBeInTheDocument();
    });
  });

  describe("filtering", () => {
    it("shows search inputs for filterable columns", () => {
      renderTableWithMockData();

      expectSearchInputCount(2);
    });

    it("does not render a search filter for columns with disabled filtering", () => {
      const columns = mockColumns();
      columns[1].enableColumnFilter = false;
      columns[2].enableColumnFilter = false;

      renderTable(columns, mockData());

      expectSearchInputCount(1);
    });

    it("filters data", async () => {
      const {table, columns} = renderTableWithMockData();
      columns.pop();

      const inputs = searchInputs();
      await user.type(inputs[0], "c");

      expectDataInDocument(
        [
          {col1: "abc", col2: "pq"},
          {col1: "abcd", col2: "p"},
        ],
        columns
      );
      expectDataNotInDocument(
        [
          {col1: "a", col2: "pqrs"},
          {col1: "ab", col2: "pqr"},
        ],
        columns
      );
      expect(table.querySelectorAll(".rt-tbody .rt-tr")).toHaveLength(2);
    });

    it("resets the filter when the search query is erased", async () => {
      const {data, columns} = renderTableWithMockData();

      const inputs = searchInputs();
      await user.type(inputs[1], "s");
      await user.type(inputs[1], "{backspace}");

      expectDataInDocument(data, columns);
    });

    it("filters data when multiple filters are used", async () => {
      const {columns} = renderTableWithMockData();
      columns.pop();

      const inputs = searchInputs();
      await user.type(inputs[0], "c");
      await user.type(inputs[1], "q");

      expectDataInDocument([{col1: "abc", col2: "pq"}], columns);
      expectDataNotInDocument(
        [
          {col1: "a", col2: "pqrs"},
          {col1: "ab", col2: "pqr"},
          {col1: "abcd", col2: "p"},
        ],
        columns
      );
    });

    it("filters data with when a select filter is used", async () => {
      const {columns} = renderTableWithMockData();
      columns.shift();
      columns.shift();

      const selectFilter = screen.getByRole("combobox");

      await user.selectOptions(selectFilter, "David");
      expectDataInDocument([{col3: "David"}, {col3: "David"}, {col3: "David"}], columns);
      expectDataNotInDocument([{col3: "Ivan"}], columns);

      await user.selectOptions(selectFilter, "Ivan");
      expectDataInDocument([{col3: "Ivan"}], columns);
      expectDataNotInDocument([{col3: "David"}, {col3: "David"}, {col3: "David"}], columns);
    });

    it("uses the options given by a column's filterOptions in a select filter", async () => {
      const columns = mockColumns();
      columns[2].meta.filterOptions = [
        {value: "Ivan", text: "Ivan K."},
        {value: "Bob", text: "Bob L."},
      ];
      renderTable(columns, mockData(), null);

      const options = within(screen.getByRole("combobox")).getAllByRole("option");
      expect(options.map(option => option.textContent)).toEqual([
        "All (4)",
        "Ivan K. (1)",
        "Bob L. (0)",
      ]);

      await user.selectOptions(screen.getByRole("combobox"), "Ivan");
      expect(screen.getByText("abcd")).toBeInTheDocument();
      expect(screen.queryByText("abc")).not.toBeInTheDocument();
    });

    it("shows row counts in the select filter label", async () => {
      renderTableWithMockData();

      const selectFilter = screen.getByRole("combobox");
      const options = selectFilter.querySelectorAll("option");

      expect(options[0].textContent).toContain("All (4)");
      expect(options[1].textContent).toContain("David (3)");
      expect(options[2].textContent).toContain("Ivan (1)");
    });

    it("filtering and sorting work together", async () => {
      const {table, columns} = renderTableWithMockData();

      const inputs = searchInputs();
      await user.type(inputs[0], "abc");
      await clickHeader("col3");
      await clickHeader("col3");

      expectRowsInTableInOrder(table, columns, [
        {col1: "abcd", col2: "p", col3: "Ivan"},
        {col1: "abc", col2: "pq", col3: "David"},
      ]);
    });

    it("names text filters after their column header", () => {
      const columns = [
        {accessorKey: "col1", header: () => "First column"},
        {accessorKey: "col2", header: "col2", meta: {filterVariant: "case-sensitive-text"}},
      ];
      renderTable(columns, mockData());

      expect(
        screen.getByRole("textbox", {name: `${defaultSearchPlaceholderText()} First column`})
      ).toBeInTheDocument();
      expect(screen.getByRole("textbox", {name: `${I18n.t("search")} col2`})).toBeInTheDocument();
    });

    it("names select filters after their column header", () => {
      const {columns} = renderTableWithMockData();

      expect(screen.getByRole("combobox", {name: columns[2].header})).toBeInTheDocument();
    });
  });

  describe("checking and unchecking of the select column checkboxes", () => {
    it("checks the select column checkboxes when the select column header checkbox is selected", async () => {
      const {table} = renderTableWithMockData({enableRowSelection: true});
      const header = table.querySelector(".rt-thead.-header");
      const selectAllCheckbox = within(header).getByRole("checkbox");

      expect(selectAllCheckbox).not.toBeChecked();
      await user.click(selectAllCheckbox);
      expect(selectAllCheckbox).toBeChecked();

      const body = document.querySelector(".rt-tbody");
      const rowCheckboxes = within(body).getAllByRole("checkbox");
      rowCheckboxes.forEach(checkbox => expect(checkbox).toBeChecked());
    });

    it("unchecks the select column checkboxes when the select column header checkbox is unselected", async () => {
      const {table} = renderTableWithMockData({enableRowSelection: true});
      const header = table.querySelector(".rt-thead.-header");
      const selectAllCheckbox = within(header).getByRole("checkbox");
      await user.click(selectAllCheckbox);
      await user.click(selectAllCheckbox);
      expect(selectAllCheckbox).not.toBeChecked();

      const body = document.querySelector(".rt-tbody");
      const rowCheckboxes = within(body).getAllByRole("checkbox");
      rowCheckboxes.forEach(checkbox => expect(checkbox).not.toBeChecked());
    });

    it("names the select column checkboxes", () => {
      renderTableWithMockData({enableRowSelection: true});

      expect(
        screen.getByRole("checkbox", {name: I18n.t("table.select_all_rows")})
      ).toBeInTheDocument();
      expect(screen.getAllByRole("checkbox", {name: I18n.t("table.select_row")})).toHaveLength(
        mockData().length
      );
    });

    it("names each row's checkbox after its row header cell", () => {
      const [firstColumn, ...otherColumns] = mockColumns();
      const columns = [{...firstColumn, meta: {rowheader: true}}, ...otherColumns];
      renderTable(columns, mockData(), null, {enableRowSelection: true});

      expect(screen.getAllByRole("rowheader")).toHaveLength(mockData().length);
      mockData().forEach(({col1}) =>
        expect(
          screen.getByRole("checkbox", {name: `${I18n.t("table.select_row")} ${col1}`})
        ).toBeInTheDocument()
      );
    });
  });
});

describe("Table with grouped column headers", () => {
  it("renders one filter row for the visible leaf columns and filters their data", async () => {
    const user = userEvent.setup();
    const columns = [
      {id: "group", header: "Grouped columns", columns: mockColumns()},
      {accessorKey: "col4", header: "Unfiltered", enableColumnFilter: false},
    ];
    const {table} = renderTable(columns, mockData(), null, {
      initialState: {columnVisibility: {col2: false}},
    });

    expectTextInDocument("Grouped columns");
    const filterRows = table.querySelectorAll(".rt-thead.-filters > .rt-tr");
    expect(filterRows).toHaveLength(1);
    expect(filterRows[0]).toHaveAttribute("aria-rowindex", "3");
    expect(within(filterRows[0]).getAllByRole("columnheader")).toHaveLength(3);
    expect(within(filterRows[0]).getAllByRole("textbox")).toHaveLength(1);
    expect(within(filterRows[0]).getAllByRole("combobox")).toHaveLength(1);
    expect(screen.queryByRole("textbox", {name: defaultSearchPlaceholderText("col2")})).toBeNull();

    await user.type(
      screen.getByRole("textbox", {name: defaultSearchPlaceholderText("col1")}),
      "abc"
    );
    expectTextNotInDocument("a");
    expectTextNotInDocument("ab");
    expectTextInDocument("abc");
    expectTextInDocument("abcd");
    expect(screen.getByRole("grid")).toHaveAttribute("aria-rowcount", "5");
  });
});
