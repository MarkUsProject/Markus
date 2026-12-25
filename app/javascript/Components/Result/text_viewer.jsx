import React from "react";
import Prism from "prismjs";
import MarkdownPreview from "../markdown_preview";
import {TextAnnotationManager} from "../../common/annotations/text_annotation_manager";

const PREVIEWABLE_FILE_TYPES = ["markdown", "html"];

export class TextViewer extends React.PureComponent {
  constructor(props) {
    super(props);
    this.state = {
      copy_success: false,
      font_size: 1,
      content: null,
      preview_file: false,
    };
    this.highlight_root = null;
    this.annotation_manager = null;
    this.raw_content = React.createRef();
    this.file_preview = React.createRef();
    this.abortController = null;
    this.unpreview_from_annotation = false;
  }

  getContentFromProps(props, state) {
    if (props.url) {
      return state.content;
    } else {
      return props.content;
    }
  }

  // Retrieves content used by the component.
  getContent() {
    return this.getContentFromProps(this.props, this.state);
  }

  componentWillUnmount() {
    if (this.abortController) {
      this.abortController.abort();
    }
    window.removeEventListener("resize", this.resize_file_preview);
  }

  resize_file_preview = () => {
    const preview = this.file_preview.current?.querySelector(".preview");
    if (!preview) return;

    const availableHeight = Math.max(0, window.innerHeight - preview.getBoundingClientRect().top);
    preview.style.maxHeight = `${availableHeight}px`;
    preview.style.minHeight = `${availableHeight}px`;
  };

  componentDidMount() {
    this.highlight_root = this.raw_content.current.parentNode;

    let textViewerFontSize = localStorage.getItem("text_viewer_font_size");
    if (textViewerFontSize !== null) {
      try {
        if (isNaN(textViewerFontSize) || textViewerFontSize.trim() === "") {
          throw new Error("Local storage item 'text_viewer_font_size' is not a number.");
        }
        this.setState({font_size: Number(textViewerFontSize)});
      } catch (error) {
        localStorage.removeItem("text_viewer_font_size");
        console.error("An error occurred:", error.message);
      }
    }

    // Fetch content from a URL if it is passed as a prop. The URL should point to plaintext data.
    if (this.props.url) {
      this.fetchContent(this.props.url)
        .then(content =>
          this.setState({content: content}, () => this.props.setLoadingCallback(false))
        )
        .catch(error => {
          this.props.setLoadingCallback(false);
          if (error instanceof DOMException) return;
          console.error(error);
        });
    }

    if (this.getContent()) {
      this.ready_annotations();
    }
  }

  fetchContent(url) {
    if (this.abortController) {
      // Stops ongoing fetch requests. It's ok to call .abort() after the fetch has already completed,
      // fetch simply ignores it.
      this.abortController.abort();
    }
    // Reinitialize the controller, because the signal can't be reused after the request has been aborted.
    this.abortController = new AbortController();

    return fetch(url, {signal: this.abortController.signal})
      .then(response => {
        if (response.status === 413) {
          const errorMessage = I18n.t("submissions.oversize_submission_file");
          this.props.setErrorMessageCallback(errorMessage);
          throw new Error(errorMessage);
        } else {
          return response.text();
        }
      })
      .then(content => content.replace(/\r?\n/gm, "\n"));
  }

  componentDidUpdate(prevProps, prevState) {
    if (this.props.url && this.props.url !== prevProps.url) {
      // The URL has updated, so the content needs to be fetched using the new URL.
      this.fetchContent(this.props.url)
        .then(content =>
          this.setState({content: content}, () => {
            this.props.setLoadingCallback(false);
            this.postInitContent(prevProps, prevState);
          })
        )
        .catch(error => {
          this.props.setLoadingCallback(false);
          if (error instanceof DOMException) return;
          console.error(error);
        });
    } else {
      this.postInitContent(prevProps, prevState);
    }

    if (prevState.preview_file && !this.state.preview_file) {
      this.highlight_root = this.raw_content.current.parentNode;
      const from_annotation = this.unpreview_from_annotation;
      this.unpreview_from_annotation = false;
      this.ready_annotations(from_annotation);
      if (!from_annotation) {
        this.scrollToTop();
      }
    }

    if (!prevState.preview_file && this.state.preview_file) {
      this.resize_file_preview();
      window.addEventListener("resize", this.resize_file_preview);
    }
  }

  postInitContent(prevProps, prevState) {
    const content = this.getContentFromProps(this.props, this.state);
    const prevContent = this.getContentFromProps(prevProps, prevState);

    if (content && (content !== prevContent || this.props.annotations !== prevProps.annotations)) {
      this.ready_annotations();
      this.setState({copy_success: false});
    } else if (this.props.focusLine !== prevProps.focusLine) {
      this.scrollToLine(this.props.focusLine);
    }
    if (prevState.font_size !== this.state.font_size && this.highlight_root !== null) {
      this.highlight_root.style.fontSize = this.state.font_size + "em";
    }
  }

  /**
   * Post-processes text contents and display in three ways:
   *
   * 1. Apply syntax highlighting
   * 2. Display annotations
   * 3. Scroll to line numbered this.props.focusLine
   */
  ready_annotations = (scroll_to_line = true) => {
    if (this.state.preview_file) {
      this.unpreview_from_annotation = true;
      this.setState({preview_file: false});
      return;
    }

    this.run_syntax_highlighting();

    if (this.annotation_manager !== null) {
      this.annotation_manager.annotation_text_displayer.hide();
    }

    this.highlight_root.style.fontSize = this.state.font_size + "em";

    if (this.props.resultView) {
      window.annotation_type = window.ANNOTATION_TYPES.CODE;

      window.annotation_manager = new TextAnnotationManager(this.raw_content.current.children);
      this.annotation_manager = window.annotation_manager;
    }

    this.props.annotations.forEach(this.display_annotation);
    if (scroll_to_line) {
      this.scrollToLine(this.props.focusLine);
    }
  };

  render_preview_component = fileType => {
    switch (fileType) {
      case "markdown":
        return <MarkdownPreview id="markdown-preview" content={this.getContent()} />;
      case "html":
        return (
          <iframe
            className="preview"
            id="html-preview"
            key={this.props.url}
            srcDoc={this.getContent()}
            sandbox="allow-scripts allow-forms allow-modals"
            style={{width: "100%", display: "block"}}
          />
        );
    }
  };

  run_syntax_highlighting = () => {
    Prism.highlightElement(this.raw_content.current, false);
    let nodeLines = [];
    let currLine = document.createElement("span");
    currLine.classList.add("source-line");
    let currChildren = [];
    for (let node of this.raw_content.current.childNodes) {
      // Note: SourceCodeLine.glow assumes text nodes are wrapped in <span> elements
      let textContainer = document.createElement("span");
      let className = node.nodeType === Node.TEXT_NODE ? "" : node.className;
      textContainer.className = className;

      const splits = node.textContent.split("\n");
      for (let i = 0; i < splits.length - 1; i++) {
        textContainer.textContent = splits[i] + "\n";
        currLine.append(...currChildren, textContainer);
        nodeLines.push(currLine);
        currLine = document.createElement("span");
        currLine.classList.add("source-line");
        currChildren = [];
        textContainer = document.createElement("span");
        textContainer.className = className;
      }

      textContainer.textContent = splits[splits.length - 1];
      currLine.append(...currChildren, textContainer);
    }
    if (currLine.textContent.length > 0) {
      nodeLines.push(currLine);
    }
    this.raw_content.current.replaceChildren(
      ...nodeLines,
      this.raw_content.current.lastChild.cloneNode(true)
    );
  };

  change_font_size = (event, delta) => {
    event.preventDefault();
    let font_size = Math.max(this.state.font_size + delta, 0.25);
    this.setState({font_size: font_size});
    localStorage.setItem("text_viewer_font_size", font_size);
  };

  display_annotation = annotation => {
    let content;
    if (!annotation.deduction) {
      content = annotation.content;
    } else {
      content =
        annotation.content + " [" + annotation.criterion_name + ": -" + annotation.deduction + "]";
    }

    if (annotation.is_remark) {
      content += ` (${I18n.t("results.annotation.remark_flag")})`;
    }

    this.annotation_manager.addAnnotation(
      annotation.annotation_text_id,
      content,
      {
        start: parseInt(annotation.line_start, 10),
        end: parseInt(annotation.line_end, 10),
        column_start: parseInt(annotation.column_start, 10),
        column_end: parseInt(annotation.column_end, 10),
      },
      annotation.id,
      annotation.is_remark
    );
  };

  // Scroll to display the given line.
  scrollToLine = lineNumber => {
    if (this.highlight_root === null || lineNumber === undefined || lineNumber === null) {
      return;
    }

    const line = this.highlight_root.querySelector(`span.source-line:nth-of-type(${lineNumber})`);
    if (line) {
      line.scrollIntoView();
    }
  };

  scrollToTop = () => {
    let node = this.highlight_root;
    while (node) {
      if (node.nodeType === Node.ELEMENT_NODE) {
        node.scrollTop = 0;
      }
      node = node.parentNode;
    }
  };

  copyToClipboard = event => {
    event.preventDefault();
    const content = this.getContent();

    // Prevents from copying `null` or `undefined` to the clipboard. An empty string is ok to copy.
    if (content || content === "") {
      navigator.clipboard.writeText(content).then(() => {
        this.setState({copy_success: true});
      });
    } else {
      console.warn(`Tried to copy content with value ${content} to the clipboard.`);
      this.setState({copy_success: false});
    }
  };

  render() {
    const preElementName = `code-${this.props.submission_file_id}`;

    return (
      <React.Fragment>
        <div className="toolbar">
          <div className="toolbar-actions">
            {PREVIEWABLE_FILE_TYPES.includes(this.props.type) && (
              <a onClick={() => this.setState({preview_file: !this.state.preview_file})}>
                {this.state.preview_file
                  ? I18n.t("results.view_source")
                  : I18n.t("results.preview")}
              </a>
            )}
            {(!PREVIEWABLE_FILE_TYPES.includes(this.props.type) || !this.state.preview_file) && (
              <React.Fragment>
                <a href="#" onClick={this.copyToClipboard}>
                  {this.state.copy_success ? "✔ " : ""}
                  {I18n.t("results.copy_text")}
                </a>
                <a href="#" onClick={event => this.change_font_size(event, 0.25)}>
                  +A
                </a>
                <a href="#" onClick={event => this.change_font_size(event, -0.25)}>
                  -A
                </a>
              </React.Fragment>
            )}
          </div>
        </div>
        {this.state.preview_file ? (
          <div ref={this.file_preview}>{this.render_preview_component(this.props.type)}</div>
        ) : (
          <pre name={preElementName} className="line-numbers">
            <code ref={this.raw_content} className={`language-${this.props.type}`}>
              {this.getContent()}
            </code>
          </pre>
        )}
      </React.Fragment>
    );
  }
}
