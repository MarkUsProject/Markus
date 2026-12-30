import {act, createEvent, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {TextViewer} from "../Result/text_viewer";
import fetchMock from "jest-fetch-mock";
import userEvent from "@testing-library/user-event";
import {BinaryViewer} from "../Result/binary_viewer";

describe("TextViewer", () => {
  const successfulFetchResp = "File content";
  const loadingCallback = jest.fn();
  const errorCallback = jest.fn();
  const getItemMock = jest.spyOn(Storage.prototype, "getItem");
  const props = {
    annotations: [],
    focusLine: null,
    submission_file_id: 1,
    setLoadingCallback: loadingCallback,
    setErrorMessageCallback: errorCallback,
  };

  afterEach(() => {
    jest.clearAllMocks();
    fetchMock.resetMocks();
  });

  describe("file preview", () => {
    describe("viewing a markdown file", () => {
      it("should show the file preview button", () => {
        render(<TextViewer {...props} type="markdown" content="# MARKDOWN" />);
        expect(screen.getByText(I18n.t("results.preview"))).toBeInTheDocument();
      });

      it("should replace the source with the markdown preview when rendered", async () => {
        const {container} = render(<TextViewer {...props} type="markdown" content="# MARKDOWN" />);

        expect(screen.getByText(I18n.t("results.preview"))).toBeInTheDocument();
        expect(screen.getByText(I18n.t("results.copy_text"))).toBeInTheDocument();
        expect(screen.getByText("+A")).toBeInTheDocument();
        expect(screen.getByText("-A")).toBeInTheDocument();
        expect(container.querySelector("pre")).toBeInTheDocument();

        await userEvent.click(screen.getByText(I18n.t("results.preview")));

        expect(screen.getByText(I18n.t("results.view_source"))).toBeInTheDocument();
        expect(screen.queryByText(I18n.t("results.preview"))).not.toBeInTheDocument();
        expect(screen.queryByText(I18n.t("results.copy_text"))).not.toBeInTheDocument();
        expect(screen.queryByText("+A")).not.toBeInTheDocument();
        expect(screen.queryByText("-A")).not.toBeInTheDocument();
        expect(container.querySelector("pre")).not.toBeInTheDocument();
        expect(container.querySelector(".preview")).toBeInTheDocument();

        expect(screen.getByText("MARKDOWN")).toBeInTheDocument();
      });
    });

    describe("viewing a html file", () => {
      it("should show the file preview button", () => {
        render(<TextViewer {...props} type="html" content="<html><p>HTML</p></html>" />);
        expect(screen.getByText(I18n.t("results.preview"))).toBeInTheDocument();
      });

      it("should replace the source with the html preview when rendered", async () => {
        const {container} = render(
          <TextViewer {...props} type="html" content="<html><p>HTML</p></html>" />
        );

        expect(screen.getByText(I18n.t("results.preview"))).toBeInTheDocument();
        expect(screen.getByText(I18n.t("results.copy_text"))).toBeInTheDocument();
        expect(screen.getByText("+A")).toBeInTheDocument();
        expect(screen.getByText("-A")).toBeInTheDocument();
        expect(container.querySelector("pre")).toBeInTheDocument();

        await userEvent.click(screen.getByText(I18n.t("results.preview")));

        expect(screen.getByText(I18n.t("results.view_source"))).toBeInTheDocument();
        expect(screen.queryByText(I18n.t("results.preview"))).not.toBeInTheDocument();
        expect(screen.queryByText(I18n.t("results.copy_text"))).not.toBeInTheDocument();
        expect(screen.queryByText("+A")).not.toBeInTheDocument();
        expect(screen.queryByText("-A")).not.toBeInTheDocument();
        expect(container.querySelector("pre")).not.toBeInTheDocument();

        const iframe = container.querySelector(".preview");
        expect(iframe).toBeInTheDocument();
        expect(iframe).toHaveAttribute("srcdoc", "<html><p>HTML</p></html>");
      });
    });
  });

  it("should not follow the toolbar links, which would scroll the page to the top", async () => {
    Object.defineProperty(navigator, "clipboard", {
      configurable: true,
      value: {writeText: jest.fn().mockResolvedValue()},
    });
    render(<TextViewer {...props} content="copied" />);

    for (const label of [I18n.t("results.copy_text"), "+A", "-A"]) {
      const link = screen.getByText(label);
      const click = createEvent.click(link);
      await act(async () => fireEvent(link, click));
      expect(click.defaultPrevented).toBe(true);
    }
    expect(navigator.clipboard.writeText).toHaveBeenCalledWith("copied");
  });

  it.each(["markdown", "html"])(
    "should keep the scroll position when switching a %s file between preview and source",
    async type => {
      const {container} = render(<TextViewer {...props} type={type} content="content" />);
      const scrolled = [container, document.documentElement];
      scrolled.forEach(node => (node.scrollTop = 500));

      for (const label of ["results.view_source", "results.preview", "results.view_source"]) {
        const link = screen.queryByText(I18n.t(label));
        if (link) await userEvent.click(link);
        expect(scrolled.map(node => node.scrollTop)).toEqual([500, 500]);
      }
      expect(screen.getByText(I18n.t("results.preview"))).toBeInTheDocument();
      scrolled.forEach(node => (node.scrollTop = 0));
    }
  );

  it("should save font size to localStorage when font size change", async () => {
    jest.spyOn(Storage.prototype, "setItem");

    render(<TextViewer {...props} />);
    userEvent.click(screen.getByText("+A"));

    await waitFor(() => {
      expect(localStorage.setItem).toHaveBeenCalledWith("text_viewer_font_size", 1.25);
    });
  });

  it("should remove local storage text_viewer_font_size when it is not a number", async () => {
    localStorage.setItem("text_viewer_font_size", "not a number");
    const consoleError = jest.spyOn(global.console, "error").mockImplementation(() => {});

    render(<TextViewer {...props} />);

    await waitFor(() => {
      expect(localStorage.getItem("text_viewer_font_size")).toBeNull();
    });
    expect(consoleError).toHaveBeenCalledWith(
      "An error occurred:",
      "Local storage item 'text_viewer_font_size' is not a number."
    );
    consoleError.mockRestore();
  });

  it("should render using font size from localStorage", async () => {
    getItemMock.mockReturnValue("3");

    const {container} = render(<TextViewer {...props} />);
    const element = container.querySelector(".line-numbers");

    await waitFor(() => {
      expect(element).toHaveStyle("font-size: 3em");
    });
  });

  it("should render its text content when the content ends with a new line", () => {
    render(<TextViewer {...props} content={"def f(n: int) -> int:\n    return n + 1\n"} />);

    expect(screen.getByText("def f(n: int) -> int:")).toBeInTheDocument();
  });

  it("should render its text content when the content doesn't end with a new line", () => {
    render(<TextViewer {...props} content={"def f(n: int) -> int:"} />);

    expect(screen.getByText("def f(n: int) -> int:")).toBeInTheDocument();
  });

  it("should fetch content when a URL is passed", async () => {
    fetchMock.mockOnce(successfulFetchResp);

    render(<TextViewer {...props} url={"/"} />);

    await waitFor(() => {
      expect(fetchMock).toHaveBeenCalledTimes(1);
      expect(screen.getByText(successfulFetchResp)).toBeInTheDocument();
    });
  });

  it("should call loading callback loading", async () => {
    fetchMock.mockOnce(successfulFetchResp);

    render(<TextViewer {...props} url={"/"} />);

    await waitFor(() => {
      expect(fetchMock).toHaveBeenCalledTimes(1);

      expect(loadingCallback.mock.calls).toHaveLength(1);
      expect(loadingCallback.mock.calls[0][0]).toBe(false);

      expect(errorCallback.mock.calls).toHaveLength(0);
    });
  });

  it("should call an error callback when the requested file content is too large", async () => {
    fetchMock.mockOnce({}, {status: 413});
    const consoleError = jest.spyOn(global.console, "error").mockImplementation(() => {});

    render(<TextViewer {...props} url={"/"} />);

    await waitFor(() => {
      expect(fetchMock).toHaveBeenCalledTimes(1);
      expect(errorCallback.mock.calls).toHaveLength(1);
      expect(errorCallback.mock.calls[0][0]).toEqual(
        I18n.t("submissions.oversize_submission_file")
      );

      expect(loadingCallback.mock.calls).toHaveLength(1);
      expect(loadingCallback.mock.calls[0][0]).toBe(false);
    });
    expect(consoleError).toHaveBeenCalledWith(
      new Error(I18n.t("submissions.oversize_submission_file"))
    );
    consoleError.mockRestore();
  });

  it("should console error on error", async () => {
    const fetchError = new Error("fetch error");
    fetchMock.mockRejectOnce(fetchError);
    const mockedConsoleError = jest.spyOn(global.console, "error").mockImplementation(() => {});

    render(<TextViewer {...props} url={"/"} />);

    await waitFor(() => {
      expect(fetchMock).toHaveBeenCalledTimes(1);
      expect(mockedConsoleError).toHaveBeenCalledWith(fetchError);
    });
    mockedConsoleError.mockRestore();
  });

  it("should not perform a fetch request if the URL hasn't changed", async () => {
    fetchMock.mockOnce(successfulFetchResp);
    const {rerender} = await render(<TextViewer {...props} url={"/"} />);
    await rerender(<TextViewer {...props} url={"/"} />);
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it("should render on the same component that doesn't remount on prop update", async () => {
    fetchMock.mockOnce(successfulFetchResp);

    const {rerender} = await render(<TextViewer {...props} url={"/"} />);
    await screen.findByText(successfulFetchResp);

    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(screen.getByText(successfulFetchResp)).toBeInTheDocument();

    // Prepare a different fetch response to test component rerender
    fetchMock.mockOnce(successfulFetchResp.repeat(2));

    await rerender(<TextViewer {...props} url={"/double"} />);
    await screen.findByText(successfulFetchResp.repeat(2));

    expect(fetchMock).toHaveBeenCalledTimes(2);
    expect(screen.queryByText(successfulFetchResp)).not.toBeInTheDocument();
    expect(screen.getByText(successfulFetchResp.repeat(2))).toBeInTheDocument();
  });
});
