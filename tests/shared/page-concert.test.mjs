// Tests for concert mode on the iPad's score page (decision record 0036 section 4, the spec score-reading section 5,
// v1.7 e-7): only the pages and the player's marks show. Run in Node on the compiled module and on Web/score.css:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const css = readFileSync(new URL("../../src/ipad/App/Web/score.css", import.meta.url), "utf8");

/** The selectors score.css hides in concert mode. */
function hiddenInConcert() {
    const rule = css.match(/body\[data-concert\] :is\(([^)]*)\) \{ display: none; \}/);
    assert.ok(rule, "score.css hides what concert mode does not show");
    return rule[1].split(",").map((selector) => selector.trim());
}

test("concert mode hides the selection, the playheads, the phrase marks, the analysis, Check, the versions and Expand", () => {
    const hidden = hiddenInConcert();
    for (const mark of [".sel-band", ".sel-handle", ".playhead", ".ph-black", ".ph-sel", ".phrase-ink", ".phrase-mark", ".ring", ".check-flag", ".perf-marker", ".marker", "#focus"]) {
        assert.ok(hidden.includes(mark), `${mark} is not shown in concert mode`);
    }
});

test("the player's marks stay: the pen's strokes, the colouring and the bookmarks (spec §5, answer 8а)", () => {
    const hidden = hiddenInConcert();
    for (const mark of ["#ink", ".mark", ".hl", ".bmb", ".page"]) {
        assert.ok(!hidden.includes(mark), `${mark} stays in concert mode`);
    }
    assert.match(css, /body\[data-concert\] \.page :is\(g\.note, g\.chord, g\.rest\):is\([^)]*\.sel-picked[^)]*\.highlight[^)]*\) \{\s*fill: var\(--notation\)/,
        "notes the app tinted show in the notation's colour");
});

test("the page is told concert mode on and off", async () => {
    const attributes = new Set();
    globalThis.document = { body: { toggleAttribute: (name, on) => (on ? attributes.add(name) : attributes.delete(name)) } };
    const { concert } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-concert.js");
    concert({ on: true });
    assert.ok(attributes.has("data-concert"));
    concert({ on: false });
    assert.ok(!attributes.has("data-concert"));
    delete globalThis.document;
});
