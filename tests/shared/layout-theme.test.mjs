// The theme's choices (0018 section 13, Scripts/layout).
//   node --test tests/shared   (after a build: the theme's helper is the compiled wwwroot/js)

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { attributesFor, readChoice } from "../../src/shared/wwwroot/js/layout/theme.js";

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

