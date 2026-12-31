// The contract of two places compared: the functions src/ipad/App/Web/compare.js offers the iPad app (window.compare), the fields each takes
// and the messages the page posts are exactly what tests/contracts/compare-page.json lists; the app's ComparePage
// (Platform/ComparePage.swift) is checked against the same file by ComparePageContractTests on macOS.
//   node --test tests/shared   (needs no build: it reads the page's source)

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { offered, readPaths } from "./page-contract.mjs";

const root = new URL("../../", import.meta.url);
const read = (path) => readFileSync(new URL(path, root), "utf8");
const contract = JSON.parse(read("tests/contracts/compare-page.json"));
const page = read("src/ipad/App/Web/compare.js");
const sheet = read("src/shared/Scripts/score/compare-sheet.ts");

const sorted = (list) => [...list].sort();
const fieldsOf = (name) => {
    const body = new RegExp(`export interface ${name} \\{([^]*?)\\n\\}`).exec(sheet);
    assert.ok(body, `${name} is in the source`);
    return sorted([...body[1].matchAll(/^ {4}(\w+): /gm)].map((match) => match[1]));
};

test("the page offers exactly the functions the app's CompareCommand names, each with an example", () => {
    assert.deepEqual(sorted(offered(page, "compare")), sorted(contract.commands));
    assert.deepEqual(sorted(Object.keys(contract.arguments)), sorted(contract.commands));
    for (const name of ["show", "sound"]) {
        assert.deepEqual(sorted(readPaths(page, name).filter((path) => path !== "" && !path.includes("."))), sorted(Object.keys(contract.arguments[name])), name);
    }
});

test("an example has exactly the fields the sheet names", () => {
    const { show, sound } = contract.arguments;
    for (const [example, name] of [[show, "Compared"], [show.rows[0], "ComparedRow"], [show.differences[0], "Difference"], [show.folds[0], "Fold"], [sound, "Sounding"]]) {
        assert.deepEqual(sorted(Object.keys(example)), fieldsOf(name), name);
    }
});

test("the messages are exactly what a press on the page is", () => {
    const kinds = [...sheet.match(/export type ComparePress = ([^\n]+);/)[1].matchAll(/\{ (\w+): (\w+) \}/g)].map(([, kind, type]) => [kind, type === "true" ? "boolean" : type]);
    assert.deepEqual(kinds.map(([kind]) => kind), contract.events);
    assert.deepEqual(contract.messages.map((message) => [Object.keys(message)[0], typeof Object.values(message)[0]]), kinds);
});

test("the app engraves the notes for the room and the size the page gives them", () => {
    const engraver = read("src/ipad/App/MotiffLab/Platform/CompareEngraver.swift");
    assert.equal(/static let most = ([\d.]+)/.exec(engraver)[1], /const MOST = ([\d.]+)/.exec(sheet)[1]);
    const narrow = /@media \(max-width: (\d+)px\)/.exec(read("src/ipad/App/Web/compare.css"))[1];
    assert.equal(/static let titleMiddleLeast: CGFloat = (\d+)/.exec(read("src/ipad/App/MotiffLab/Platform/Polka/PolkaBarMeasures.swift"))[1], narrow);
});
