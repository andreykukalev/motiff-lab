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

/** A page whose signs lie where they are put: a letter 9 wide, the icon 21 before a label's words, a number 28 high. */
function signedDocument() {
    const children = [];
    const element = (tag) => {
        const made = {
            tag, className: "", style: {}, dataset: {}, textContent: "", inner: "",
            setAttribute() {}, append(child) { made.inner = child.textContent; }, remove: () => children.splice(children.indexOf(made), 1),
            classList: { add: (name) => { made.className += ` ${name}`; } },
            get offsetWidth() { return made.className.endsWith("comma") ? 13 : made.className.startsWith("label-sign") ? 21 + made.inner.length * 9 : made.textContent.length * 9; },
            get offsetHeight() { return made.className.includes("number") ? 28 : 24; },
            getBoundingClientRect() {
                const [left, top, width, height] = [made.style.left, made.style.top, made.style.width ?? made.offsetWidth, made.style.height ?? made.offsetHeight].map(Number.parseFloat);
                return { left, top, width, height, right: left + width, bottom: top + height };
            },
        };
        return made;
    };
    const kinds = [["label-sign", ".label-sign"], ["label-mark", ".label-mark"], ["phrase-mark", ".phrase-mark"], ["number", ".number"], ["number", "body > .phrase-sign,"], ["name", ".name"], ["name", "body > .phrase-sign,"], ["comma", "body > .phrase-sign,"], ["comma", ".comma"], ["letter", "body > .phrase-sign,"], ["part", "body > .phrase-sign,"]];
    const named = (selector) => children.filter((child) => kinds.some(([kind, part]) => child.className.split(" ").includes(kind) && selector.includes(part))
        && (!selector.includes("[data-phrase=") || selector.includes(`"${child.dataset.phrase}"`)));
    return {
        children, createElement: element, fonts: { status: "loaded" }, documentElement: {}, querySelectorAll: named,
        querySelector: (selector) => named(selector)[0] ?? null, body: { append: (child) => children.push(child), toggleAttribute() {} },
    };
}

/**
 * Runs `check` on a page of two close systems, the second one's top line 55 under the first one's foot: with the page's commands,
 * `box`, where the sign or target of a kind with these data lies, and `rooms`, how much lower the signs drawn want each system.
 * `hanging` are the boxes of the first system's notes.
 */
async function onTwoSystems(check, hanging = []) {
    const document = signedDocument();
    const drawn = document.querySelector;
    const notes = hanging.map((box) => ({ getBoundingClientRect: () => ({ ...box, width: box.right - box.left, height: box.bottom - box.top }) }));
    const above = { querySelectorAll: (selector) => selector.includes("g.note") ? notes : [] };
    document.querySelector = (selector) => selector.includes('[id="a"]') ? { closest: () => above } : drawn(selector);
    const signs = document.querySelectorAll;
    const page = { getBoundingClientRect: () => ({ left: 0, top: 0, right: 600, bottom: 800, width: 600, height: 800 }) };
    document.querySelectorAll = (selector) => selector === '#pages > .page[data-page="1"]' ? [page] : signs(selector);
    const kit = { ...measures, "--polka-measure-label-sign-above": "58px", "--polka-measure-label-sign-icon": "15px", "--polka-measure-phrase-number-above": "50px", "--polka-measure-phrase-letter": "24px", "--polka-space-2xs": "2px",
        "--polka-measure-phrase-comma-left": "19px", "--polka-measure-phrase-comma-above": "27px" };
    const systems = [
        { page: 1, id: "a", tick: 0, end: 1920, system: 0, left: 100, right: 500, staves: [{ top: 100, bottom: 120 }, { top: 150, bottom: 170 }] },
        { page: 1, id: "b", tick: 1920, end: 3840, system: 1, left: 100, right: 300, staves: [{ top: 225, bottom: 245 }, { top: 275, bottom: 295 }] },
        { page: 1, id: "c", tick: 3840, end: 5760, system: 1, left: 300, right: 500, staves: [{ top: 225, bottom: 245 }, { top: 275, bottom: 295 }] },
    ];
    Object.assign(globalThis, {
        document, window: { scrollX: 0, scrollY: 0, webkit: { messageHandlers: { score: { postMessage() {} } } } },
        CSS: { escape: (id) => id }, getComputedStyle: () => ({ getPropertyValue: (name) => kit[name] ?? "" }),
    });
    const box = (kind, data = {}) => document.children.find((child) => child.className.split(" ").includes(kind)
        && Object.entries(data).every(([key, value]) => child.dataset[key] === String(value)))?.getBoundingClientRect();
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { labelMarks } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-labels.js");
        const { phraseMarks, showSelectedPhrase } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrases.js");
        const { forgetSignRooms, signRoomsOn } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-sign-room.js");
        state.geometry = { bars: systems, barAt: (tick) => systems.find((bar) => bar.tick <= tick && tick < bar.end) };
        const rooms = () => {
            const [wanted] = signRoomsOn([{ systems: [0, 1] }]);
            forgetSignRooms();
            return wanted;
        };
        check({ labelMarks, phraseMarks, choose: showSelectedPhrase, box, rooms });
        labelMarks({ labels: [] });
        phraseMarks({ end: 0, phrases: [] });
    } finally {
        for (const name of ["document", "window", "CSS", "getComputedStyle"]) {
            delete globalThis[name];
        }
    }
}

test("over one bar the label is the nearest to the notes and the phrase's number over it, each with its touch target whole", () =>
    onTwoSystems(({ labelMarks, phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: [{ number: 2, tick: 1920, end: 5760, name: "ответ", label: "2" }] });
        const [number, name] = [box("number"), box("name")];
        assert.equal(number.top, 225 - 50, "at the kit's height with no label there");
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "арпеджио", label: "Метка" }] });
        const [sign, press, target] = [box("label-sign"), box("label-mark"), box("phrase-mark", { phrase: 2 })];
        assert.equal(sign.top, 225 - 58);
        assert.ok(box("number").bottom <= sign.top && box("name").bottom <= sign.top, "the number and its name over it");
        assert.deepEqual([box("number").left, box("name").width], [number.left, name.width], "at their start, the name whole");
        assert.equal(target.bottom, press.top);
        assert.deepEqual([target.height, press.height], [44, 44]);
        labelMarks({ labels: [] });
        assert.deepEqual([box("number"), box("name")], [number, name], "back at the kit's height without it");
    }));

test("the number stands over its bar's label where a printed mark lifts the label alone, and over one led high", () =>
    onTwoSystems(({ labelMarks, phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: [{ number: 1, tick: 0, end: 5760, label: "1" }] });
        const label = { onset: 0, end: 1920, text: "арпеджио", label: "Метка" };
        labelMarks({ labels: [label] });
        assert.ok(box("label-sign").bottom < 45, "the label stands over the mark");
        assert.ok(box("number").bottom <= box("label-mark").top);
        labelMarks({ labels: [{ ...label, onset: 1920, end: 3840 }] });
        assert.equal(box("number").top, 50, "back at the kit's height with the label over another bar");
        labelMarks({ labels: [] });
    }, [{ left: 105, top: 42, right: 495, bottom: 49 }]));

test("the systems move apart by what a sign lacks under a low note, and by none once it is gone", () =>
    onTwoSystems(({ phraseMarks, labelMarks, box, rooms }) => {
        phraseMarks({ end: 5760, phrases: [{ number: 2, tick: 1920, end: 3840, label: "2" }] });
        assert.deepEqual(rooms(), [0, 190 + 2 - box("number").top]);
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "арпеджио", label: "Метка" }] });
        assert.deepEqual(rooms(), [0, 190 + 2 - box("number").top], "more with a label under the number");
        labelMarks({ labels: [] });
        phraseMarks({ end: 5760, phrases: [] });
        assert.deepEqual(rooms(), [0, 0]);
    }, [{ left: 105, top: 150, right: 130, bottom: 190 }]));

test("a divided phrase chosen moves no system: its letters' room is kept before they show", () =>
    onTwoSystems(({ phraseMarks, choose, rooms, box }) => {
        phraseMarks({ end: 5760, phrases: [{ number: 1, tick: 0, end: 5760, label: "1", parts: [{ index: 0, letter: "а", tick: 0, label: "а" }, { index: 1, letter: "б", tick: 1920, label: "б" }] }] });
        const kept = rooms();
        assert.equal(kept[1], 190 + 2 - (225 - 50));
        choose(1);
        assert.ok(box("letter") !== undefined);
        assert.ok(Math.abs(rooms()[1] - kept[1]) <= 0.5);
        choose(undefined);
    }, [{ left: 105, top: 150, right: 130, bottom: 190 }]));
