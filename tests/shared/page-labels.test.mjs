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
            // A canvas: the words' ink as high as their line, 24.
            getContext: () => ({ measureText: () => ({ fontBoundingBoxAscent: 18, fontBoundingBoxDescent: 6, actualBoundingBoxAscent: 18, actualBoundingBoxDescent: 6 }) }),
            get offsetWidth() { return made.className.endsWith("comma") ? 13 : made.className.startsWith("label-sign") ? 21 + made.inner.length * 9 : made.textContent.length * 9; },
            get offsetHeight() { return made.className.includes("number") ? 28 : 24; },
            getBoundingClientRect() {
                const [left, top, width, height] = [made.style.left, made.style.top, made.style.width ?? made.offsetWidth, made.style.height ?? made.offsetHeight].map(Number.parseFloat);
                return { left, top, width, height, right: left + width, bottom: top + height };
            },
        };
        return made;
    };
    const kinds = [["label-sign", ".label-sign"], ["label-mark", ".label-mark"], ["phrase-mark", ".phrase-mark"], ["number", ".number"], ["number", "body > .phrase-sign,"], ["name", ".name"], ["name", "body > .phrase-sign,"], ["comma", "body > .phrase-sign,"], ["comma", ".comma"]];
    const named = (selector) => children.filter((child) => kinds.some(([kind, part]) => child.className.split(" ").includes(kind) && selector.includes(part))
        && (!selector.includes("[data-phrase=") || selector.includes(`"${child.dataset.phrase}"`)));
    return {
        children, createElement: element, fonts: { status: "loaded" }, documentElement: {}, querySelectorAll: named,
        querySelector: (selector) => named(selector)[0] ?? null, body: { append: (child) => children.push(child), toggleAttribute() {} },
    };
}

/**
 * Runs `check` on a page of two close systems, the second one's top line 55 under the first one's foot, its first bar
 * ending at `barline`: with the page's commands and `box`, where the sign or target of a kind with these data lies.
 * `hanging` are the boxes of the first system's notes.
 */
async function onCloseSystems(barline, check, hanging = []) {
    const document = signedDocument();
    const drawn = document.querySelector;
    const notes = hanging.map((box) => ({ getBoundingClientRect: () => ({ ...box, width: box.right - box.left, height: box.bottom - box.top }) }));
    const above = { querySelectorAll: (selector) => selector.includes("g.note") ? notes : [] };
    document.querySelector = (selector) => selector.includes('[id="a"]') ? { closest: () => above } : drawn(selector);
    const kit = { ...measures, "--polka-measure-label-sign-above": "58px", "--polka-measure-label-sign-icon": "15px", "--polka-measure-phrase-number-above": "50px", "--polka-measure-phrase-number": "28px",
        "--polka-measure-phrase-comma-left": "19px", "--polka-measure-phrase-comma-above": "27px" };
    const systems = [
        { id: "a", tick: 0, end: 1920, system: 0, left: 100, right: 500, staves: [{ top: 100, bottom: 120 }, { top: 150, bottom: 170 }] },
        { id: "b", tick: 1920, end: 3840, system: 1, left: 100, right: barline, staves: [{ top: 225, bottom: 245 }, { top: 275, bottom: 295 }] },
        { id: "c", tick: 3840, end: 5760, system: 1, left: barline, right: 500, staves: [{ top: 225, bottom: 245 }, { top: 275, bottom: 295 }] },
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
        const { phraseMarks } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrases.js");
        state.geometry = { bars: systems, barAt: (tick) => systems.find((bar) => bar.tick <= tick && tick < bar.end) };
        check({ labelMarks, phraseMarks, box });
        labelMarks({ labels: [] });
        phraseMarks({ end: 0, phrases: [] });
    } finally {
        for (const name of ["document", "window", "CSS", "getComputedStyle"]) {
            delete globalThis[name];
        }
    }
}

const threePhrases = [
    { number: 1, tick: 0, end: 1920, label: "1" }, { number: 2, tick: 1920, end: 3840, name: "ответ, вопрос левой", label: "2" }, { number: 3, tick: 3840, end: 5760, label: "3" },
];

test("between close systems a label's icon stays in its phrase, whose name is cut for it and whole again without it", () =>
    onCloseSystems(300, ({ labelMarks, phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: threePhrases });
        const whole = box("name");
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "арпеджио", label: "Метка" }] });
        const [sign, name, next] = [box("label-sign"), box("name"), 312];
        assert.ok(sign.top + (sign.height - 15) / 2 >= 170, "under the system above");
        assert.equal(sign.width, 15, "the icon alone");
        assert.ok(sign.right < next, "before the next phrase's number");
        assert.ok(name.right <= sign.left - 8, "the name ends before it");
        assert.ok(name.right < whole.right);
        const target = box("phrase-mark", { phrase: 2 });
        assert.ok(target.right <= box("label-mark").left, "and its number's target too");
        labelMarks({ labels: [] });
        assert.deepEqual(box("name"), whole, "whole again");
    }));

test("a name cut for a label's icon leaves the next number its touch target: that phrase's label keeps off it", () =>
    onCloseSystems(300, ({ labelMarks, phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: threePhrases });
        const next = box("phrase-mark", { phrase: 3 });
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "арпеджио", label: "Метка" }, { onset: 3840, end: 5760, text: "арпеджио", label: "Метка" }] });
        assert.deepEqual(box("phrase-mark", { phrase: 3 }), next);
        assert.ok(box("label-mark", { onset: 3840 }).left >= next.right);
    }));

test("a label shorter than its phrase, between close systems, moves the phrase's name right after its icon", () =>
    onCloseSystems(160, ({ labelMarks, phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: [threePhrases[0], { ...threePhrases[1], end: 5760 }] });
        const whole = box("name");
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "арпеджио", label: "Метка" }] });
        const [sign, name] = [box("label-sign"), box("name")];
        assert.ok(sign.right <= 172, "in its own place");
        assert.deepEqual([name.left, name.width], [sign.right + 8, whole.width], "whole, right after the icon");
        assert.ok(box("phrase-mark", { phrase: 2 }).right <= name.left, "the number's target gives up the name's room");
        labelMarks({ labels: [] });
        assert.deepEqual(box("name"), whole, "back beside its number");
    }));

test("a low note of the system above does not take the name away: it moves after the icon, as its phrase would draw it", () =>
    onCloseSystems(160, ({ labelMarks, phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: [threePhrases[0], { ...threePhrases[1], end: 5760 }] });
        const whole = box("name");
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "арпеджио", label: "Метка" }] });
        assert.deepEqual([box("name")?.left, box("name")?.width], [box("label-sign").right + 8, whole.width]);
    }, [{ left: 165, top: 150, right: 490, bottom: 180 }]));

test("a number comes down between close systems, clear of a low note above it; its touch target stays at the kit's height", () =>
    onCloseSystems(300, ({ phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: [{ number: 2, tick: 1920, end: 3840, label: "2" }] });
        assert.equal(box("number").top, 188, "its ink, 2 under its box's top, starts where the note ends");
        assert.equal(box("phrase-mark").top, 175);
    }, [{ left: 105, top: 150, right: 130, bottom: 190 }]));

test("a name that came down between close systems ends before the comma beside a label's icon too", () =>
    onCloseSystems(160, ({ labelMarks, phraseMarks, box }) => {
        phraseMarks({ end: 5760, phrases: [{ number: 2, tick: 1920, end: 5760, name: "ответ, вопрос левой, потом снова тема", label: "2" }] });
        const comma = box("comma");
        assert.equal(comma.left, 481);
        labelMarks({ labels: [{ onset: 1920, end: 3840, text: "арпеджио", label: "Метка" }] });
        assert.ok(box("name").left >= box("label-sign").right + 8, "moved after the icon");
        assert.ok(box("name").right <= comma.left - 8);
    }, [{ left: 105, top: 150, right: 130, bottom: 190 }]));
