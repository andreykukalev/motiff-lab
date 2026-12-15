// The kit «Полка» in code (0041): the typed Swift tokens, the notes page's CSS and the icon catalogue are what
// tools/polka/build.mjs makes of design/polka, the faces the text styles name are bundled with their licences, and the
// components take every value from the tokens.
//   node --test tests/shared   (node tools/polka/build.mjs rewrites the generated files)

import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join, relative } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

import { CATALOGUE, CSS, FACES, FONTS, MEASURES, NAMESPACE, TOKENS, outputs, readIcons, readJson, swiftName } from "../../tools/polka/build.mjs";

const root = new URL("../../", import.meta.url);
const read = (path) => readFileSync(new URL(path, root)).toString();
const kit = "src/ipad/App/MotiffLab/Platform/Polka";

function filesUnder(path) {
    const top = fileURLToPath(root);
    return readdirSync(join(top, path), { recursive: true, withFileTypes: true })
        .filter((entry) => entry.isFile())
        .map((entry) => relative(top, join(entry.parentPath, entry.name)));
}

test("the generated files are what tools/polka/build.mjs makes of design/polka (run it after a change to the kit)", () => {
    const files = outputs();
    for (const [path, content] of Object.entries(files)) assert.equal(read(path), content, path);
    const catalogue = filesUnder(CATALOGUE).sort();
    assert.deepEqual(catalogue, Object.keys(files).filter((path) => path.startsWith(`${CATALOGUE}/`)).sort(), "a file in the catalogue the kit has not got");
});

test("every one of the kit's 78 icons is a vector image set under its namespace, without the drawing's metadata", () => {
    const icons = readIcons();
    assert.equal(Object.keys(icons).length, 78);
    const namespace = JSON.parse(read(`${CATALOGUE}/${NAMESPACE}/Contents.json`));
    assert.equal(namespace.properties["provides-namespace"], true);
    for (const name of Object.keys(icons)) {
        const set = JSON.parse(read(`${CATALOGUE}/${NAMESPACE}/${name}.imageset/Contents.json`));
        assert.equal(set.properties["preserves-vector-representation"], true, name);
        assert.equal(set.properties["template-rendering-intent"], "template", name);
        const svg = read(`${CATALOGUE}/${NAMESPACE}/${name}.imageset/${set.images[0].filename}`);
        assert.doesNotMatch(svg, /<metadata|c2pa|currentColor/, name);
    }
});

test("the notes page's CSS has every colour of both themes and every measure", () => {
    const tokens = readJson(TOKENS);
    const css = read(CSS);
    const [light, dark] = css.split(':root[data-polka-theme="dark"]');
    for (const [name, token] of Object.entries(tokens.color)) {
        if (name.startsWith("$") || !token.$value) continue;
        assert.match(light, new RegExp(`--polka-color-${name}: `), name);
    }
    for (const name of Object.keys(tokens.color.dark).filter((name) => !name.startsWith("$"))) {
        assert.match(dark, new RegExp(`--polka-color-${name}: `), `dark ${name}`);
    }
    for (const name of Object.keys(readJson(MEASURES)).filter((name) => !name.startsWith("$"))) {
        assert.match(light, new RegExp(`--polka-measure-${name}: `), name);
    }
});

test("every face a text style names is bundled with its family's licence and registered in Info.plist", () => {
    const tokens = readJson(TOKENS);
    const faces = readJson(FACES).faces;
    for (const [name, style] of Object.entries(tokens.typography).filter(([name]) => !name.startsWith("$"))) {
        const family = style.$value.fontFamily.replace(/^\{font\.family\.|\}$/g, "");
        assert.ok(faces.some((face) => face.family === family && face.weight === style.$value.fontWeight), `${name}: ${family} ${style.$value.fontWeight}`);
    }
    const bundled = readdirSync(new URL(`${FONTS}/`, root));
    for (const face of faces) assert.ok(bundled.includes(face.file), face.file);
    for (const licence of ["OFL-GolosText.txt", "OFL-OldStandardTT.txt", "OFL-Caveat.txt", "OFL-NotoMusic.txt"]) {
        assert.match(read(`${FONTS}/${licence}`), /SIL OPEN FONT LICENSE/i, licence);
    }
    const plist = read("src/ipad/App/Config/Info.plist");
    const registered = [...plist.split("<key>UIAppFonts</key>")[1].split("</array>")[0].matchAll(/<string>(.+?)<\/string>/g)].map((match) => match[1]);
    assert.deepEqual(registered, faces.map((face) => `PolkaFonts/${face.file}`));
    assert.match(read("src/ipad/App/project.yml"), /- path: PolkaFonts\n\s+type: folder/);
});

test("every measure the kit's tokens lack says where the kit or the canvas states it", () => {
    for (const [name, measure] of Object.entries(readJson(MEASURES)).filter(([name]) => !name.startsWith("$"))) {
        assert.ok(measure.$source?.length > 0, name);
        assert.equal(swiftName(name).includes("-"), false, name);
    }
});

// "Never a hand-written value in UI code": the components name tokens; a number other than 0, 1 or 2 (a count, a half),
// a colour or a system font outside the generated files is a value the kit does not give.
// The screens built of the kit are held to the same: the piece screen (Workspace/PolkaPiece) and the library
// (Workspace/PolkaLibrary).
test("the kit's components and the screens built of them take every value from the tokens", () => {
    const generated = new Set(["PolkaTokens.swift", "PolkaIconName.swift", "PolkaValues.swift"]);
    const swiftIn = (folder) => readdirSync(new URL(`${folder}/`, root)).filter((name) => name.endsWith(".swift") && !generated.has(name)).map((name) => `${folder}/${name}`);
    const screens = ["PolkaPiece", "PolkaLibrary"].flatMap((folder) => swiftIn(`src/ipad/App/MotiffLab/Workspace/${folder}`));
    const sources = [...swiftIn(kit), ...screens];
    assert.ok(sources.length > 20);
    for (const name of sources) {
        const code = read(name).replace(/\/\/.*$/gm, "").replace(/"(?:[^"\\]|\\.)*"/g, '""');
        for (const match of code.matchAll(/(?<![\w.])\d+(?:\.\d+)?(?![\w.])/g)) {
            assert.ok(["0", "1", "2"].includes(match[0]), `${name}: ${match[0]} at ${code.slice(0, match.index).split("\n").length}`);
        }
        assert.doesNotMatch(code, /Color\(red|UIColor\(red|0x[0-9A-Fa-f]|\.system\(size|Font\.system|\.font\(\.(?:body|title|headline|caption)/, name);
    }
    assert.ok(existsSync(new URL(`${kit}/PolkaTokens.swift`, root)));
});
