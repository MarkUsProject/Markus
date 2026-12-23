import FileManager from "../file_manager/file_manager";
import {buildFileTree, parentFolderKey} from "../file_manager/file_tree";

import {act, createEvent, fireEvent, render, screen, within} from "@testing-library/react";
import userEvent from "@testing-library/user-event";

describe("For the submissions managed by the FileManager component", () => {
  const files_sample = [
    {
      id: 136680,
      url: "test.url",
      filename: '<img src="" /><a href=""> HelloWorld.java</a>',
      raw_name: "HelloWorld.java",
      last_revised_date: "Saturday, May 14, 2022, 09:15:24 PM EDT",
      last_modified_revision: "58ca2e15254aa63c4d41cb5db7dfc398b6bda3fb",
      revision_by: "c5anthei",
      submitted_date: "Saturday, May 14, 2022, 09:15:24 PM EDT",
      type: "java",
      key: "HelloWorld.java",
      modified: 1652577324,
      relativeKey: "HelloWorld.java",
    },
    {
      id: 136700,
      url: "test2.url",
      filename: '<img src="" /><a href=""> deferred-process.jpg</a>',
      raw_name: "deferred-process.jpg",
      last_revised_date: "Saturday, May 14, 2022, 09:15:24 PM EDT",
      last_modified_revision: "58ca2e15254aa63c4d41cb5db7dfc398b6bda3fb",
      revision_by: "c5anthei",
      submitted_date: "Saturday, May 14, 2022, 09:15:24 PM EDT",
      type: "image",
      key: "deferred-process.jpg",
      modified: 1652577324,
      relativeKey: "deferred-process.jpg",
    },
  ];

  beforeEach(() => {
    render(<FileManager files={files_sample} />);
  });

  // We shouldn't test whether clicking on an <a> element with download enabled will trigger the download, as that is
  // internal HTML built-in.
  // Instead, we can test if for each given file, an <a> element is generated with the correct download and href props.
  it(
    "each file is rendered with a hyperlink/tag element with href being the file url " +
      "and download being the filename",
    () => {
      files_sample.forEach(file => {
        const link = screen.getByRole("link", {
          name: I18n.t("download_the", {item: file.raw_name}),
        });
        expect(link).toHaveAttribute("href", file.url);
        expect(link).toHaveAttribute("download", file.raw_name);
      });
    }
  );
});

describe("FileManager", () => {
  const files = [
    {key: "README.md", url: "readme.url", submitted_date: "May 14", revision_by: "c5anthei"},
    {key: "src/"},
    {key: "src/main.py", url: "main.url", submitted_date: "May 15", revision_by: "c5bennet"},
    {key: "src/lib/util.py", url: "util.url", submitted_date: "May 16", revision_by: "c5anthei"},
    {key: "empty/"},
    {key: "file10.txt", url: "file10.url"},
    {key: "file9.txt", url: "file9.url"},
  ];

  let props;

  const renderFileManager = (extraProps = {}) => {
    props = {
      files,
      noFilesMessage: "No files",
      onActionBarAddFileClick: jest.fn(),
      onActionBarSubmitURLClick: jest.fn(),
      onCreateFiles: jest.fn(),
      onCreateFolder: jest.fn(),
      onDeleteFile: jest.fn(),
      onDeleteFolder: jest.fn(),
      onSelectFile: jest.fn(),
      downloadAllURL: "download.all",
      ...extraProps,
    };
    return render(<FileManager {...props} />);
  };

  // The names shown in the table's row headers, in order
  const shownNames = () =>
    screen.getAllByRole("rowheader").map(cell => cell.querySelector("button")?.textContent);

  const nameButton = name => screen.getByRole("button", {name});
  const rowOf = name => nameButton(name).closest('[role="row"]');
  const actionLink = name => screen.queryByRole("button", {name});

  describe("its files and folders", () => {
    let rerender;
    beforeEach(() => ({rerender} = renderFileManager()));

    it("shows the top folder's folders first, then its files, each in natural order", () => {
      expect(shownNames()).toEqual(["empty", "src", "file9.txt", "file10.txt", "README.md"]);
    });

    it("shows a file's submitted date and the user who revised it", () => {
      const row = rowOf("README.md");
      expect(within(row).getByText("May 14")).toBeInTheDocument();
      expect(within(row).getByText("c5anthei")).toBeInTheDocument();
    });

    it("shows a dash for a file without a submitted date", () => {
      expect(within(rowOf("file9.txt")).getByText("-")).toBeInTheDocument();
    });

    it.each([
      ["photo.gif", "fa-file-image"],
      ["scan.HEIC", "fa-file-image"],
      ["diagram.svg", "fa-file-image"],
      ["notes.pdf", "fa-file-pdf"],
      ["main.py", "fa-file"],
      ["Makefile", "fa-file"],
    ])("shows an icon for the type of %s", (name, iconClass) => {
      rerender(<FileManager {...props} files={[{key: name, url: "file.url"}]} />);
      expect(rowOf(name).querySelector(`svg.${iconClass}`)).toBeInTheDocument();
    });

    it("shows a folder's contents when its name is clicked, and hides them when clicked again", async () => {
      await userEvent.click(nameButton("src"));
      expect(nameButton("src")).toHaveAttribute("aria-expanded", "true");
      expect(shownNames()).toEqual([
        "empty",
        "src",
        "lib",
        "main.py",
        "file9.txt",
        "file10.txt",
        "README.md",
      ]);

      await userEvent.click(nameButton("src"));
      expect(nameButton("src")).toHaveAttribute("aria-expanded", "false");
      expect(screen.queryByRole("button", {name: "main.py"})).not.toBeInTheDocument();
    });

    it("indents the contents of a folder", async () => {
      await userEvent.click(nameButton("src"));
      await userEvent.click(nameButton("lib"));
      // The stylesheet indents each row by its --depth
      expect(nameButton("util.py").parentElement).toHaveStyle({"--depth": "2"});
    });

    it("keeps folders open when the files change", async () => {
      await userEvent.click(nameButton("src"));
      rerender(<FileManager {...props} files={[...files, {key: "src/new.py"}]} />);
      // react-table resets expanded rows after the data changes in a microtask
      await act(async () => {});
      expect(nameButton("src")).toHaveAttribute("aria-expanded", "true");
      expect(screen.getByRole("button", {name: "new.py"})).toBeInTheDocument();
    });
  });

  describe("selecting", () => {
    beforeEach(() => {
      // In jsdom, document.hasFocus() is false while focus moves between elements; in browsers it is
      // true unless the whole window has lost focus
      jest.spyOn(document, "hasFocus").mockReturnValue(true);
      renderFileManager();
    });

    afterEach(() => document.hasFocus.mockRestore());

    it("selects a file when its row is clicked and passes it to onSelectFile", async () => {
      await userEvent.click(rowOf("README.md"));
      expect(rowOf("README.md")).toHaveClass("selected");
      expect(props.onSelectFile).toHaveBeenCalledWith(
        expect.objectContaining({key: "README.md", relativeKey: "README.md", url: "readme.url"})
      );
    });

    it("selects a folder without calling onSelectFile", async () => {
      await userEvent.click(rowOf("src"));
      expect(rowOf("src")).toHaveClass("selected");
      expect(props.onSelectFile).not.toHaveBeenCalled();
    });

    it("selects only one row at a time", async () => {
      await userEvent.click(rowOf("README.md"));
      await userEvent.click(rowOf("file9.txt"));
      expect(rowOf("README.md")).not.toHaveClass("selected");
      expect(rowOf("file9.txt")).toHaveClass("selected");
    });

    it("clears the selection when the user clicks outside the browser", async () => {
      await userEvent.click(rowOf("README.md"));
      await userEvent.click(document.body);
      expect(rowOf("README.md")).not.toHaveClass("selected");
    });

    it("clears the selection when the user clicks outside after clicking a row's date", async () => {
      await userEvent.click(within(rowOf("README.md")).getByText("May 14"));
      await userEvent.click(document.body);
      expect(rowOf("README.md")).not.toHaveClass("selected");
    });

    it("clears the selection when the user tabs out of the browser", async () => {
      const outside = document.createElement("button");
      document.body.appendChild(outside);
      await userEvent.click(nameButton("README.md"));
      act(() => outside.focus());
      expect(rowOf("README.md")).not.toHaveClass("selected");
      outside.remove();
    });

    it("keeps the selection when the window loses focus", async () => {
      await userEvent.click(nameButton("README.md"));
      document.hasFocus.mockReturnValue(false);
      act(() => document.activeElement.blur());
      expect(rowOf("README.md")).toHaveClass("selected");
    });
  });

  describe("its action bar", () => {
    it("adds a file to the top folder when nothing is selected", async () => {
      renderFileManager();
      await userEvent.click(actionLink(I18n.t("upload_the", {item: I18n.t("file")})));
      expect(props.onActionBarAddFileClick).toHaveBeenCalledWith(null);
    });

    it("adds a file to the selected folder", async () => {
      renderFileManager();
      await userEvent.click(rowOf("src"));
      await userEvent.click(actionLink(I18n.t("upload_the", {item: I18n.t("file")})));
      expect(props.onActionBarAddFileClick).toHaveBeenCalledWith("src/");
    });

    it("adds a file to the folder holding the selected file", async () => {
      renderFileManager();
      await userEvent.click(nameButton("src"));
      await userEvent.click(rowOf("main.py"));
      await userEvent.click(actionLink(I18n.t("upload_the", {item: I18n.t("file")})));
      expect(props.onActionBarAddFileClick).toHaveBeenCalledWith("src/");
    });

    it("says submit rather than upload when submitting items", () => {
      renderFileManager({isSubmittingItems: true});
      expect(actionLink(I18n.t("submit_the", {item: I18n.t("file")}))).toBeInTheDocument();
    });

    it("submits a URL to the selected folder when URL submission is enabled", async () => {
      renderFileManager({enableUrlSubmit: true});
      await userEvent.click(rowOf("src"));
      await userEvent.click(
        actionLink(I18n.t("submit_the", {item: I18n.t("submissions.student.link")}))
      );
      expect(props.onActionBarSubmitURLClick).toHaveBeenCalledWith("src/");
    });

    it("hides URL submission when it is not enabled", () => {
      renderFileManager();
      expect(
        actionLink(I18n.t("submit_the", {item: I18n.t("submissions.student.link")}))
      ).not.toBeInTheDocument();
    });

    it("links to download all files", () => {
      renderFileManager();
      expect(actionLink(I18n.t("download_the", {item: I18n.t("all")}))).toHaveAttribute(
        "href",
        "download.all"
      );
    });

    it("shows delete as unavailable when nothing is selected", () => {
      renderFileManager();
      expect(actionLink(I18n.t("delete"))).not.toBeInTheDocument();
      expect(screen.getByText(I18n.t("delete")).closest("li")).toHaveClass("disabled");
    });

    it("shows only the download link when read only", () => {
      renderFileManager({readOnly: true});
      expect(screen.getAllByRole("listitem")).toHaveLength(1);
      expect(actionLink(I18n.t("download_the", {item: I18n.t("all")}))).toBeInTheDocument();
    });

    it("hides actions that are disabled", async () => {
      renderFileManager({disableActions: {addFolder: true, deleteFolder: true}});
      expect(actionLink(I18n.t("add_folder"))).not.toBeInTheDocument();
      await userEvent.click(rowOf("src"));
      expect(actionLink(I18n.t("delete"))).not.toBeInTheDocument();
      await userEvent.click(rowOf("README.md"));
      expect(actionLink(I18n.t("delete"))).toBeInTheDocument();
    });
  });

  describe("adding a folder", () => {
    beforeEach(() => renderFileManager());

    const folderNameInput = () =>
      screen.getByRole("textbox", {name: I18n.t("submissions.repo_browser.folder_name")});

    it("creates a folder in the top folder when nothing is selected", async () => {
      await userEvent.click(actionLink(I18n.t("add_folder")));
      expect(folderNameInput()).toHaveFocus();
      expect(folderNameInput()).toHaveValue(I18n.t("submissions.repo_browser.new_folder"));

      await userEvent.keyboard("docs{Enter}");
      expect(props.onCreateFolder).toHaveBeenCalledWith("docs/");
      expect(screen.queryByRole("textbox", {name: /folder/i})).not.toBeInTheDocument();
    });

    it("creates a folder in the selected folder, opening it", async () => {
      await userEvent.click(rowOf("empty"));
      await userEvent.click(actionLink(I18n.t("add_folder")));
      expect(nameButton("empty")).toHaveAttribute("aria-expanded", "true");

      await userEvent.keyboard("docs{Enter}");
      expect(props.onCreateFolder).toHaveBeenCalledWith("empty/docs/");
    });

    it("does not create a folder whose name is blank or has a slash", async () => {
      await userEvent.click(actionLink(I18n.t("add_folder")));
      await userEvent.keyboard("{Backspace}{Enter}");
      await userEvent.keyboard("a/b{Enter}");
      expect(props.onCreateFolder).not.toHaveBeenCalled();
    });

    it("stops adding the folder when Escape is pressed", async () => {
      await userEvent.click(actionLink(I18n.t("add_folder")));
      await userEvent.keyboard("{Escape}");
      expect(screen.queryByRole("textbox", {name: /folder/i})).not.toBeInTheDocument();
      expect(props.onCreateFolder).not.toHaveBeenCalled();
    });

    it("stops adding the folder when the name loses focus", async () => {
      await userEvent.click(actionLink(I18n.t("add_folder")));
      await userEvent.click(rowOf("README.md"));
      expect(screen.queryByRole("textbox", {name: /folder/i})).not.toBeInTheDocument();
    });

    it("shows the new folder first in its folder, above the folders already in it", async () => {
      await userEvent.click(rowOf("src"));
      await userEvent.click(actionLink(I18n.t("add_folder")));
      const rowHeaders = screen.getAllByRole("rowheader");
      const draftIndex = rowHeaders.findIndex(cell => within(cell).queryByRole("textbox"));
      expect(rowHeaders[draftIndex - 1]).toHaveTextContent("src");
      expect(rowHeaders[draftIndex + 1]).toHaveTextContent("lib");
    });
  });

  describe("adding a folder in a long list", () => {
    const rowHeight = 34;
    let offsetHeight, clientHeight, scrollHeight;

    beforeEach(() => {
      // Gives rows and the table a height, so that the table renders only the rows near its
      // viewport as it would in a browser
      offsetHeight = jest.spyOn(HTMLElement.prototype, "offsetHeight", "get");
      offsetHeight.mockReturnValue(rowHeight);
      clientHeight = jest.spyOn(HTMLElement.prototype, "clientHeight", "get");
      clientHeight.mockReturnValue(340);
      scrollHeight = jest.spyOn(HTMLElement.prototype, "scrollHeight", "get");
      scrollHeight.mockReturnValue(61 * rowHeight);
      HTMLElement.prototype.scrollTo = jest.fn();
    });

    afterEach(() => {
      offsetHeight.mockRestore();
      clientHeight.mockRestore();
      scrollHeight.mockRestore();
      delete HTMLElement.prototype.scrollTo;
    });

    it("scrolls the new folder into view when the list is scrolled away from it", async () => {
      const manyFiles = Array.from({length: 60}, (_, index) => ({
        key: `big/file${index + 1}.txt`,
        url: "file.url",
      }));
      const {container} = renderFileManager({files: [{key: "big/"}, ...manyFiles]});
      const body = container.querySelector(".rt-tbody");
      await userEvent.click(nameButton("big"));
      fireEvent.scroll(body, {target: {scrollTop: 50 * rowHeight}});
      await userEvent.click(nameButton("file60.txt"));
      HTMLElement.prototype.scrollTo.mockClear();
      await userEvent.click(actionLink(I18n.t("add_folder")));
      // jsdom does not scroll, so this scrolls the table to where it asked, as a browser would
      expect(HTMLElement.prototype.scrollTo).toHaveBeenCalled();
      const [{top}] = HTMLElement.prototype.scrollTo.mock.lastCall;
      fireEvent.scroll(body, {target: {scrollTop: top}});

      expect(
        screen.getByRole("textbox", {name: I18n.t("submissions.repo_browser.folder_name")})
      ).toHaveFocus();
    });
  });

  describe("deleting", () => {
    beforeEach(() => renderFileManager());

    const confirmButton = () =>
      screen.getByRole("button", {name: I18n.t("submissions.repo_browser.confirm_deletion")});

    it("deletes the selected file once confirmed", async () => {
      await userEvent.click(rowOf("README.md"));
      await userEvent.click(actionLink(I18n.t("delete")));
      expect(props.onDeleteFile).not.toHaveBeenCalled();

      await userEvent.click(confirmButton());
      expect(props.onDeleteFile).toHaveBeenCalledWith(["README.md"]);
      expect(props.onDeleteFolder).not.toHaveBeenCalled();
    });

    it("does not select the file again when the deletion is confirmed", async () => {
      await userEvent.click(rowOf("README.md"));
      await userEvent.click(actionLink(I18n.t("delete")));
      props.onSelectFile.mockClear();

      await userEvent.click(confirmButton());
      expect(props.onSelectFile).not.toHaveBeenCalled();
      expect(rowOf("README.md")).not.toHaveClass("selected");
    });

    it("deletes the selected folder once confirmed", async () => {
      await userEvent.click(rowOf("src"));
      await userEvent.click(actionLink(I18n.t("delete")));
      await userEvent.click(confirmButton());
      expect(props.onDeleteFolder).toHaveBeenCalledWith(["src/"]);
      expect(props.onDeleteFile).not.toHaveBeenCalled();
    });

    it("stops asking for confirmation when another row is selected", async () => {
      await userEvent.click(rowOf("README.md"));
      await userEvent.click(actionLink(I18n.t("delete")));
      await userEvent.click(rowOf("file9.txt"));
      expect(
        screen.queryByRole("button", {name: I18n.t("submissions.repo_browser.confirm_deletion")})
      ).not.toBeInTheDocument();
    });
  });

  describe("dropping files from the user's computer", () => {
    const droppedFile = new File(["content"], "dropped.txt", {type: "text/plain"});

    const drop = target => {
      const dataTransfer = {files: [droppedFile], types: ["Files"], dropEffect: "none"};
      fireEvent.dragOver(target, {dataTransfer});
      const dropEvent = createEvent.drop(target, {dataTransfer});
      fireEvent(target, dropEvent);
      return dropEvent;
    };

    it("adds them to the folder they are dropped on, opening it", () => {
      renderFileManager();
      drop(nameButton("src"));
      expect(props.onCreateFiles).toHaveBeenCalledWith([droppedFile], "src/");
      expect(nameButton("src")).toHaveAttribute("aria-expanded", "true");
    });

    it("adds them to the folder holding the file they are dropped on", async () => {
      renderFileManager();
      await userEvent.click(nameButton("src"));
      drop(within(rowOf("main.py")).getByText("May 15"));
      expect(props.onCreateFiles).toHaveBeenCalledWith([droppedFile], "src/");
    });

    it("adds them to the top folder when dropped on the header", () => {
      renderFileManager();
      drop(screen.getByRole("columnheader", {name: I18n.t("attributes.filename")}));
      expect(props.onCreateFiles).toHaveBeenCalledWith([droppedFile], "");
    });

    it("highlights the row the files are dragged over", () => {
      renderFileManager();
      fireEvent.dragOver(nameButton("src"), {dataTransfer: {types: ["Files"]}});
      expect(rowOf("src")).toHaveClass("dragover");
    });

    it("refuses them when read only, so the browser does not open them", () => {
      renderFileManager({readOnly: true});
      const dataTransfer = {files: [droppedFile], types: ["Files"], dropEffect: "copy"};
      fireEvent.dragOver(nameButton("src"), {dataTransfer});
      expect(dataTransfer.dropEffect).toBe("none");
      const dropEvent = createEvent.drop(nameButton("src"), {dataTransfer});
      fireEvent(nameButton("src"), dropEvent);
      expect(dropEvent.defaultPrevented).toBe(true);
      expect(props.onCreateFiles).not.toHaveBeenCalled();
    });

    it("refuses them when dropped on the action bar, so the browser does not open them", () => {
      const {container} = renderFileManager();
      const actionBar = container.querySelector(".action-bar");
      const dataTransfer = {files: [droppedFile], types: ["Files"], dropEffect: "copy"};
      fireEvent.dragOver(actionBar, {dataTransfer});
      expect(dataTransfer.dropEffect).toBe("none");
      const dropEvent = createEvent.drop(actionBar, {dataTransfer});
      fireEvent(actionBar, dropEvent);
      expect(dropEvent.defaultPrevented).toBe(true);
      expect(props.onCreateFiles).not.toHaveBeenCalled();
    });
  });

  it("shows noFilesMessage when there are no files", () => {
    renderFileManager({files: []});
    expect(screen.getByText("No files")).toBeInTheDocument();
  });
});

describe("buildFileTree", () => {
  it("creates the folders holding files that have no entries of their own", () => {
    const {rows} = buildFileTree([{key: "a/b/c.txt"}]);
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({key: "a/", name: "a", isFolder: true});
    expect(rows[0].subRows[0]).toMatchObject({key: "a/b/", name: "b", isFolder: true});
    expect(rows[0].subRows[0].subRows[0]).toMatchObject({
      key: "a/b/c.txt",
      relativeKey: "a/b/c.txt",
      name: "c.txt",
      isFolder: false,
    });
  });

  it("keeps a folder's entry when the folder is listed after its contents", () => {
    const {rows} = buildFileTree([{key: "a/b.txt"}, {key: "a/", id: 5}]);
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({key: "a/", id: 5});
    expect(rows[0].subRows).toHaveLength(1);
  });

  it("adds a new folder being named first in its folder", () => {
    const {rows} = buildFileTree([{key: "a/"}, {key: "z/"}], {draftFolderKey: "__new__/"});
    expect(rows.map(row => row.key)).toEqual(["__new__/", "a/", "z/"]);
    expect(rows[0].isDraft).toBe(true);
  });

  it("marks the item being deleted", () => {
    const {itemsByKey} = buildFileTree([{key: "a.txt"}, {key: "b.txt"}], {deletingKey: "b.txt"});
    expect(itemsByKey.get("a.txt").isDeleting).toBeUndefined();
    expect(itemsByKey.get("b.txt").isDeleting).toBe(true);
  });
});

describe("parentFolderKey", () => {
  it.each([
    ["a.txt", ""],
    ["a/b.txt", "a/"],
    ["a/b/", "a/"],
    ["a/", ""],
  ])("is %p's parent %p", (key, expected) => {
    expect(parentFolderKey(key)).toEqual(expected);
  });
});
