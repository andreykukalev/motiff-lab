// «Сыграл иначе» on the iPad's score page (2.0 stage 3, brief 4.9.4; ipad-page/page-differs.ts): a pencil mark under each
// bar Swift sends, under the bar's ink, marked or not as Swift says, drawn again where the bars are and never in focus;
// a touch of one names its bar and is no place of the selection. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

/** The few parts of the DOM the module uses: the body's children, made and removed. */
function fakeBody() {
    const children = [];
    const element = () => {
        const made = { className: "", style: {}, dataset: {}, textContent: "", labels: {}, setAttribute(name, value) { made.labels[name] = value; }, remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    return {
        children,
        document: {
            createElement: element,
            body: { append: (child) => children.push(child) },
            querySelectorAll: () => children.filter((child) => child.className.split(" ")[0] === "differ-mark"),
        },
    };
}

const bars = [
    { tick: 0, end: 1920, left: 100, right: 300, top: 50, bottom: 200, ink: { bottom: 230 } },
    { tick: 1920, end: 3840, left: 300, right: 520, top: 50, bottom: 200, ink: { bottom: 190 } },
];

test("each bar sent has its mark under the middle of the bar, below its ink; a marked one says the word", async () => {
    const { children, document } = fakeBody();
    globalThis.document = document;
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { differs, drawDiffers, tapOnDiffer } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-differs.js");
        state.geometry = { barAt: (tick) => bars.find((bar) => bar.tick <= tick && tick < bar.end) };
        const sent = [
            { tick: 0, bar: 1, on: false, label: "Такт 1: отметить «сыграл иначе»" },
            { tick: 1920, bar: 2, on: true, label: "Такт 2: сыграл иначе" },
            { tick: 9999, bar: 9, on: false, label: "a bar not on the pages" },
        ];
        assert.equal(differs({ bars: sent, word: "иначе" }), 2, "the bar the pages do not hold has none");
        const [first, second] = children;
        assert.deepEqual([first.style.left, first.style.top], ["200px", "230px"], "under the ink that hangs below the bar");
        assert.deepEqual([second.style.left, second.style.top], ["410px", "200px"], "under the bar where its ink ends higher");
        assert.deepEqual([first.className, first.textContent, first.dataset.bar], ["differ-mark", "", "1"]);
        assert.deepEqual([second.className, second.textContent, second.dataset.bar], ["differ-mark on", "иначе", "2"]);
        assert.deepEqual([first.labels["aria-pressed"], second.labels["aria-pressed"]], ["false", "true"]);
        assert.equal(second.labels["aria-label"], "Такт 2: сыграл иначе");

        assert.equal(drawDiffers(), 2);
        assert.equal(children.length, 2, "laid out again: drawn again, not twice");

        state.focus = true;
        assert.equal(drawDiffers(), 0, "none in focus");
        state.focus = false;

        const posted = [];
        globalThis.window = { webkit: { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } } };
        assert.equal(tapOnDiffer({ closest: () => second }), true);
        assert.equal(tapOnDiffer({ closest: () => null }), false, "a tap on anything else is not the mark's");
        assert.deepEqual(posted, [{ differBar: 2 }]);

        assert.equal(differs({}), 0, "the next try: the marks go");
        assert.equal(children.length, 0);
    } finally {
        delete globalThis.document;
        delete globalThis.window;
    }
});

test("a mark is pressed for its own sake, and a touch of it names its bar", () => {
    const root = new URL("../../src/shared/Scripts/score/", import.meta.url);
    assert.match(readFileSync(new URL("selection-place-layer.ts", root), "utf8"), /OWN_TARGETS = "[^"]*\.differ-mark[^"]*"/);
    assert.match(readFileSync(new URL("ipad-page/page-taps.ts", root), "utf8"), /tapOnMark\(target\) \|\| tapOnDiffer\(target\)/, "before a tap on the notes under it");
    const css = readFileSync(new URL("../../src/ipad/App/Web/score.css", import.meta.url), "utf8");
    assert.match(css, /button\.differ-mark \{[^}]*height: var\(--polka-size-touch-min\)/, "a touch target of 44");
    assert.match(css, /body:is\(\[data-concert\], \[data-notes-only\]\) :is\([^)]*\.differ-mark/, "never in sight-reading, nor with the eye closed");
});
