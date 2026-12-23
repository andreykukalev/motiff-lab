// The signs of the labels of приёмы on the iPad's score page (kit «Полка», «Метки приёмов»; ipad-page/page-labels.ts):
// each drawing tells Swift where the signs take their taps, so VoiceOver's elements lie over them. Where a sign stands is
// label-signs.test.mjs. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

/** The few parts of the DOM the module uses: the body's children, made and removed, each sign 60 by 24. */
function fakeDocument() {
    const children = [];
    const element = () => {
        const made = { className: "", style: {}, dataset: {}, textContent: "", offsetWidth: 60, offsetHeight: 24, setAttribute() {}, append() {}, remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    const named = (selector) => children.filter((child) => selector.includes(`.${child.className}`));
    return { children, createElement: element, querySelector: () => null, fonts: { status: "loaded" }, documentElement: {}, body: { append: (child) => children.push(child) }, querySelectorAll: named };
}

const measures = { "--polka-measure-phrase-number-right": "12px", "--polka-measure-label-sign-above": "40px", "--polka-space-sm": "8px", "--h-touch": "44px" };
const bars = [
    { tick: 0, end: 1920, system: 0, left: 100, right: 300, staves: [{ top: 80 }] },
    { tick: 1920, end: 3840, system: 0, left: 300, right: 520, staves: [{ top: 80 }] },
];

test("each drawing posts where every sign takes its tap, and none once the labels are gone", async () => {
    const document = fakeDocument();
    const posted = [];
    Object.assign(globalThis, {
        document, window: { webkit: { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } } },
        CSS: { escape: (id) => id }, getComputedStyle: () => ({ getPropertyValue: (name) => measures[name] ?? "" }),
    });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { labelMarks } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-labels.js");
        state.geometry = { bars, barAt: (tick) => bars.find((bar) => bar.tick <= tick && tick < bar.end) };
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "трель", label: "Метка: трель" }, { onset: 0, end: 1920, text: "сексты", label: "Метка: сексты" }] });
        const buttons = document.children.filter((child) => child.className === "label-mark");
        assert.deepEqual(posted, [{ labelSpots: [
            { onset: 0, end: 1920, left: 112, top: 30, right: 172, bottom: 74 },
            { onset: 1920, end: 3840, left: 312, top: 30, right: 372, bottom: 74 },
        ] }]);
        assert.deepEqual(buttons.map((button) => [button.style.left, button.style.top]), [["112px", "30px"], ["312px", "30px"]], "the spots are the targets drawn");
        labelMarks({ labels: [] });
        assert.deepEqual(posted.at(-1), { labelSpots: [] });
    } finally {
        for (const name of ["document", "window", "CSS", "getComputedStyle"]) {
            delete globalThis[name];
        }
    }
});
