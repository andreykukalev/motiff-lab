// The contract of the draft's sheet: the functions src/ipad/App/Web/draft.js offers the iPad app (window.draft), the fields
// each takes and the messages the sheet posts are exactly what tests/contracts/draft-page.json lists; the app's DraftPage
// (Platform/DraftPage.swift), the one place that builds the sheet's calls, is checked against the same file by
// DraftPageContractTests on macOS.
//   node --test tests/shared   (needs no build: it reads the page's source)

import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { test } from "node:test";
import { offered, readPaths } from "./page-contract.mjs";

const root = new URL("../../", import.meta.url);
const read = (path) => readFileSync(new URL(path, root), "utf8");
const contract = JSON.parse(read("tests/contracts/draft-page.json"));
const page = read("src/ipad/App/Web/draft.js");
const sheet = read("src/shared/Scripts/score/draft-sheet.ts");
const card = read("src/shared/Scripts/score/draft-card.ts");
const strip = read("src/shared/Scripts/score/draft-strip.ts");
const chords = read("src/shared/Scripts/score/draft-chords.ts");
const beside = read("src/shared/Scripts/score/draft-beside.ts");
const stretch = read("src/shared/Scripts/score/draft-stretch.ts");

const sorted = (list) => [...list].sort();

/** The fields of an interface of a TypeScript source, its own only. */
const fieldsOf = (source, name) => {
    const body = new RegExp(`interface ${name}\\b[^{]*\\{([^]*?)\\n\\}`).exec(source);
    assert.ok(body, `${name} is in the source`);
    return [...body[1].matchAll(/^ {4}(\w+): /gm)].map((match) => match[1]);
};

test("the page offers exactly the functions the app's DraftCommand names, each with an example", () => {
    assert.deepEqual(sorted(offered(page, "draft")), sorted(contract.commands));
    assert.deepEqual(sorted(Object.keys(contract.arguments)), sorted(contract.commands));
});

test("an example has exactly the fields its function reads", () => {
    for (const name of ["show", "choose", "position", "passage", "listen"]) {
        const top = readPaths(page, name).filter((path) => path !== "" && !path.includes("."));
        assert.deepEqual(sorted(top), sorted(Object.keys(contract.arguments[name])), name);
    }
});

test("the sheet shown and its rows have exactly the fields the sheet names", () => {
    const { show } = contract.arguments;
    assert.deepEqual(sorted(Object.keys(show)), sorted(fieldsOf(sheet, "Sheet")));
    assert.deepEqual(sorted(Object.keys(show.rows[0])), sorted([...fieldsOf(sheet, "SheetRow"), ...fieldsOf(card, "TryCard"), ...fieldsOf(strip, "RowNotes")]));
    assert.deepEqual(sorted(Object.keys(show.rows[0].chords[0])), sorted(fieldsOf(chords, "ChordSign")));
    assert.deepEqual(sorted(Object.keys(show.beside)), sorted(fieldsOf(beside, "BesideRow")));
});

test("the rows chosen and the turns told have exactly the fields the sheet names", () => {
    const { choose, passage } = contract.arguments;
    assert.deepEqual(sorted(Object.keys(choose)), sorted(fieldsOf(sheet, "Choice")));
    for (const turn of passage.turns) assert.deepEqual(sorted(Object.keys(turn)), sorted(fieldsOf(read("src/shared/Scripts/score/draft-rows.ts"), "Turn")));
});

test("a bar answered has exactly the fields the sheet names, and nothing else is answered", () => {
    assert.deepEqual(Object.keys(contract.answers), ["bars"]);
    for (const bar of contract.answers.bars) assert.deepEqual(sorted(Object.keys(bar)), sorted(fieldsOf(sheet, "BarSeen")));
});

test("the messages are exactly what a press on the sheet is", () => {
    const press = /export type SheetPress = ([^;]+(?:; [^;]+)*);\n/.exec(sheet)[1];
    const kinds = [...press.matchAll(/\{ (\w+): (\w+) \}/g)].map(([, kind, type]) => [kind, { string: "string", true: "boolean" }[type] ?? "object"]);
    assert.deepEqual(sorted(kinds.map(([kind]) => kind)), sorted(contract.events));
    assert.deepEqual(contract.messages.map((message) => [Object.keys(message)[0], typeof Object.values(message)[0]]), kinds);
    for (const [kind, source, type] of [["more", sheet, "More"], ["chord", chords, "ChordAt"], ["stretch", stretch, "Stretch"]]) {
        assert.deepEqual(sorted(Object.keys(contract.messages.find((message) => message[kind])[kind])), sorted(fieldsOf(source, type)));
    }
});

test("only DraftPage builds a call of the draft's page", () => {
    const folder = new URL("src/ipad/App/MotiffLab/", root);
    const builders = readdirSync(folder, { recursive: true })
        .filter((file) => file.endsWith(".swift") && /["(]return draft\./.test(readFileSync(new URL(file, folder), "utf8")));
    assert.deepEqual(builders, []);
    assert.match(readFileSync(new URL("Platform/DraftPage.swift", folder), "utf8"), /pageScript\("draft"/);
});

test("the app leaves the notes the room the page gives them beside", () => {
    const measures = JSON.parse(readFileSync(new URL("tools/polka/kit-measures.json", root), "utf8"));
    const tokens = readFileSync(new URL("src/ipad/App/MotiffLab/Platform/Polka/PolkaSizeTokens.swift", root), "utf8");
    const large = Number(/enum PolkaSpace \{[^}]*?static let lg: CGFloat = (\d+)/.exec(tokens)[1]);
    assert.match(readFileSync(new URL("src/ipad/App/MotiffLab/Platform/DraftEngraver.swift", root), "utf8"), /static let side = 2 \* PolkaSpace\.lg\n/);
    assert.equal(JSON.stringify(measures).match(/"draft-notes":\{[^}]*"\$value":"(\d+)px"/)[1], String(2 * large));
});
