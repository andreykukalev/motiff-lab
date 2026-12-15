// The theme's choices and the colour helpers the piano roll draws with (0018 section 13, Scripts/layout).
//   node --test tests/shared   (after a build: the theme and token helpers are the compiled wwwroot/js)

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { attributesFor, readChoice } from "../../src/shared/wwwroot/js/layout/theme.js";
import { mix, parseColour, withAlpha } from "../../src/shared/wwwroot/js/layout/tokens.js";

const root = new URL("../../", import.meta.url);
const read = (path) => readFileSync(new URL(path, root));

test("the theme's choices are the setting appearance.theme's, Auto first and the default", () => {
    const catalogue = read("src/backend/MotiffLab.MusicCore/Settings/SettingsCatalogue.cs").toString();
    assert.match(catalogue, /Choice\("appearance\.theme", SettingSection\.Appearance, \["auto", "daylight", "night", "slate"\], "auto"/);
    assert.equal(readChoice(null), "auto");
    assert.equal(readChoice("sepia"), "auto");
    assert.equal(readChoice("slate"), "slate");
});

test("Auto follows the device; Night stand is dark; the Slate page is dark with the slate page", () => {
    assert.deepEqual(attributesFor("auto", false), { theme: "light", page: null });
    assert.deepEqual(attributesFor("auto", true), { theme: "dark", page: null });
    assert.deepEqual(attributesFor("daylight", true), { theme: "light", page: null });
    assert.deepEqual(attributesFor("night", false), { theme: "dark", page: null });
    assert.deepEqual(attributesFor("slate", false), { theme: "dark", page: "slate" });
});

test("colours from the tokens are read, made translucent and mixed for the canvas", () => {
    assert.deepEqual(parseColour("#2F5BD6"), [47, 91, 214, 1]);
    assert.deepEqual(parseColour("#fff"), [255, 255, 255, 1]);
    assert.deepEqual(parseColour("rgba(31,28,24,.12)"), [31, 28, 24, 0.12]);
    assert.deepEqual(parseColour("rgb(1 2 3 / 50%)"), [1, 2, 3, 0.5]);
    assert.equal(parseColour("color-mix(in srgb, red, blue)"), null);
    assert.equal(withAlpha("#2F5BD6", 0.45), "rgba(47, 91, 214, 0.45)");
    assert.equal(withAlpha("rgba(31,28,24,.5)", 0.5), "rgba(31, 28, 24, 0.25)");
    assert.equal(mix("#FFFFFF", "#000000", 0.25), "rgb(191, 191, 191)");
    assert.equal(mix("#FFFFFF", "rgba(0,0,0,.5)", 0.5), "rgb(191, 191, 191)");
    assert.equal(mix("nonsense", "#000", 0.5), "nonsense");
});
