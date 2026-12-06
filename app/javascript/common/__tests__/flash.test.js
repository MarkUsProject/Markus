import {describe, expect, it, beforeEach} from "@jest/globals";
import {flashMessage} from "../flash";
import {renderFlash} from "../ajax_events";

describe("flash messages", () => {
  beforeEach(() => {
    document.body.innerHTML = `<div class="error" style="display: none">
      <div class="flash-content"></div></div>`;
  });

  it("shows HTML in a message as text", () => {
    flashMessage("<img src=x onerror=alert(1)> it's", "error");
    const content = document.querySelector(".error .flash-content");
    expect(content.querySelector("img")).toBeNull();
    expect(content.textContent).toBe("<img src=x onerror=alert(1)> it's");
  });

  it("keeps line breaks", () => {
    flashMessage("one\ntwo", "error");
    expect(document.querySelector(".error .flash-content p").innerHTML).toBe("one<br>two");
  });

  it("renders a header message with an escaped apostrophe in one piece", () => {
    const request = {
      getResponseHeader: name => (name === "X-Message-error" ? "<p>it&#39;s &amp; done</p>" : null),
    };
    renderFlash({}, request);
    const paragraphs = document.querySelectorAll(".error .flash-content p");
    expect(paragraphs).toHaveLength(1);
    expect(paragraphs[0].textContent).toBe("it's & done");
  });
});
