import { module, test } from "qunit";
import {
  embedInstagramPosts,
  embedUrl,
  reportedHeight,
} from "discourse/plugins/discourse-exige-registry/discourse/lib/instagram-embed";

const ORIGIN = "https://www.instagram.com";

module("Unit | Exige Instagram | embed", function () {
  test("embedUrl accepts only Instagram posts", function (assert) {
    assert.strictEqual(
      embedUrl(`${ORIGIN}/p/Ab-1_/`),
      `${ORIGIN}/p/Ab-1_/embed/captioned/`
    );
    assert.strictEqual(
      embedUrl(`${ORIGIN}/someone/reel/Ab1/`),
      `${ORIGIN}/reel/Ab1/embed/captioned/`
    );
    assert.strictEqual(embedUrl(`${ORIGIN}/someone/`), null);
    assert.strictEqual(embedUrl("https://example.com/p/Ab1/"), null);
    assert.strictEqual(embedUrl(undefined), null);
  });

  test("reportedHeight trusts only Instagram", function (assert) {
    const data = JSON.stringify({ type: "MEASURE", details: { height: 700 } });
    assert.strictEqual(reportedHeight({ origin: ORIGIN, data }), 700);
    assert.strictEqual(
      reportedHeight({ origin: "https://example.com", data }),
      null
    );
    assert.strictEqual(reportedHeight({ origin: ORIGIN, data: "x" }), null);
  });

  test("a post link gets a frame and stays in place", function (assert) {
    const element = document.createElement("div");
    element.innerHTML = `<div data-wrap="instagram-post"><a href="${ORIGIN}/p/Ab1/">See</a></div>
      <a href="${ORIGIN}/p/Ab2/">Not ours</a>`;

    const cleanup = embedInstagramPosts(element, "Instagram post");

    assert.dom("iframe", element).exists({ count: 1 });
    assert.dom("[data-wrap] a", element).exists();
    cleanup();
  });
});
