// The iPad's score page tells the app each time it lays its bars out (Scripts/score/ipad-page/page-layout.ts, `laid`; #1227):
// the same pages may stand in view while their bars lie elsewhere, and VoiceOver's bars are read again by it. Run in Node on
// the compiled modules:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { module, posted } from "./page-stand-in.mjs";

const { installSelection } = await module("page-selection");
const { inset, layout } = await module("page-layout");
const { pageView } = await module("page-turning");
installSelection();

/** What the page posts of its pages and its layout while `act` runs. */
function told(act) {
    posted.length = 0;
    act();
    return posted.filter((message) => message.laid || message.pages);
}

test("a new layout is told each time, though the pages in view are the same", () => {
    layout();
    assert.deepEqual(told(() => layout()), [{ laid: true }], "the width changed");
    assert.deepEqual(told(() => pageView({ turning: "pages", size: "page" })), [{ laid: true }], "«Вид страницы», which a piece just opened gets after its pages");
    assert.deepEqual(told(() => inset({ bottom: 200 })), [{ laid: true }], "a drawer over the bottom");
});

test("the same size again lays nothing out", () => {
    pageView({ turning: "pages", size: "page" });
    assert.deepEqual(told(() => pageView({ turning: "pages", size: "page" })), []);
});
