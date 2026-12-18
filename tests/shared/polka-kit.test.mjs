// The kit «Полка» in code (0041): the typed Swift tokens, the notes page's CSS and the icon catalogue are what
// tools/polka/build.mjs makes of design/polka, the faces the text styles name are bundled with their licences, and the
// components take every value from the tokens.
//   node --test tests/shared   (node tools/polka/build.mjs rewrites the generated files)

import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join, relative } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

import { CATALOGUE, CSS, FACES, FONTS, MEASURES, NAMESPACE, SWIFT_TOKENS, TOKENS, outputs, readIcons, readJson, resolve, swiftName } from "../../tools/polka/build.mjs";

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

test("every one of the kit's 80 icons is a vector image set under its namespace, without the drawing's metadata", () => {
    const icons = readIcons();
    assert.equal(Object.keys(icons).length, 80);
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

/** A colour group's tokens as the CSS names them: a colour by its name, a group's by the group and its name. */
function colourNames(group) {
    return Object.entries(group).filter(([name]) => !name.startsWith("$") && name !== "dark").flatMap(([name, token]) => (token.$value
        ? [name] : Object.keys(token).filter((key) => !key.startsWith("$")).map((key) => `${name}-${key}`)));
}

test("the notes page's CSS has every colour of both themes and every measure", () => {
    const tokens = readJson(TOKENS);
    const css = read(CSS);
    const [light, dark] = css.split(':root[data-polka-theme="dark"]');
    for (const name of colourNames(tokens.color)) assert.match(light, new RegExp(`--polka-color-${name}: `), name);
    for (const name of colourNames(tokens.color.dark)) assert.match(dark, new RegExp(`--polka-color-${name}: `), `dark ${name}`);
    for (const name of Object.keys(readJson(MEASURES)).filter((name) => !name.startsWith("$"))) {
        assert.match(light, new RegExp(`--polka-measure-${name}: `), name);
    }
});

// The kit of 15 December (kit rules, «Нажатие и включение», «Перья и маркер на тёмной странице», «Размеры, которых не было
// в таблице»): the states and the dark page's pens name other tokens, and the sizes the canvas alone gave are tokens now.
test("the pressed and on states and the dark page's pens and markers are the tokens they name, in both themes", () => {
    const tokens = readJson(TOKENS);
    assert.equal(resolve(tokens, "{color.dark.text-2}"), tokens.color.dark["text-2"].$value);
    assert.throws(() => resolve(tokens, "{color.none}"), /no token/);
    const swift = read(SWIFT_TOKENS);
    const css = read(CSS);
    const [light, dark] = css.split(':root[data-polka-theme="dark"]');
    assert.match(swift, /static let statePrimaryPressed = PolkaColorPair\(light: PolkaRGBA\(0x3F3B34\), dark: PolkaRGBA\(0xD8D1C3\)\)/);
    assert.match(swift, /static let stateToggleOn = PolkaColorPair\(light: PolkaRGBA\(0x141414\), dark: PolkaRGBA\(0xE3B65B\)\)/);
    assert.match(swift, /static let stateToggleThumb = PolkaColorPair\(light: PolkaRGBA\(0xFFFFFF\), dark: PolkaRGBA\(0x0E0D0A\)\)/);
    assert.match(swift, /static let graphite = PolkaColorPair\(light: PolkaRGBA\(0x555A63\), dark: PolkaRGBA\(0xB9BEC7\)\)/, "graphite: dark.pencil on the dark page");
    assert.match(swift, /static let yellow = PolkaColorPair\(light: PolkaRGBA\(0xF2CB2E\), dark: PolkaRGBA\(0x716020\)\)/);
    assert.match(light, /--polka-color-state-play-pressed: #A87820;/);
    assert.match(dark, /--polka-color-state-play-pressed: #C99A3C;/);
    assert.match(dark, /--polka-color-pen-graphite: #B9BEC7;/);
    assert.match(dark, /--polka-color-marker-green: #405F45;/);
    assert.doesNotMatch(css, /\{color\./, "no reference is left unresolved");
});

test("the sizes the kit gives as tokens come from tokens.json, and no measure repeats one", () => {
    const tokens = readJson(TOKENS);
    const swift = read(SWIFT_TOKENS);
    const css = read(CSS);
    assert.match(swift, /static let segmentGroup: CGFloat = 52\n/);
    assert.match(swift, /static let segment: CGFloat = 44\n/);
    assert.match(swift, /static let placeSwatch = CGSize\(width: 12, height: 20\)/);
    assert.match(swift, /static let guessDash: \[CGFloat\] = \[8, 5\]\n {4}static let guessDashCap: CGLineCap = \.butt/);
    assert.match(swift, /static let shelfPortrait: CGFloat = 124\n/);
    assert.match(swift, /static let panelPortrait: CGFloat = 482\n/);
    assert.match(swift, /static let screenPortrait = CGSize\(width: 834, height: 1194\)/);
    assert.match(css, /--polka-size-guess-dash: 8px 5px;\n {2}--polka-size-guess-dash-cap: butt;/);
    assert.match(css, /--polka-size-place-swatch-width: 12px;\n {2}--polka-size-place-swatch-height: 20px;/);
    const sized = new Set(Object.keys(tokens.size));
    for (const name of Object.keys(readJson(MEASURES)).filter((name) => !name.startsWith("$"))) {
        assert.equal(sized.has(name) || sized.has(name.replace(/-height$/, "")), false, `${name} is a token now: read size.${name}`);
    }
    for (const gone of ["segment-height", "segment-group-height", "line-width", "answer-stripe-dash", "panel-icon-tile", "panel-portrait-height"]) {
        assert.equal(gone in readJson(MEASURES), false, gone);
    }
});

// The kit of 17 December (kit rules, «Курсор звука, место и что звучит», «Игра с листа: выход сдвигом»; Andrei's answers 8
// and 9): the light strip is 48 high, the red cursor has its colours, and the slider's parts, its opacity and its
// threshold are tokens, written for the iPad and the notes page.
test("the strip, the cursor and the sight-reading slider of 17 December are the kit's tokens", () => {
    const swift = read(SWIFT_TOKENS);
    const css = read(CSS);
    const [light, dark] = css.split(':root[data-polka-theme="dark"]');
    assert.match(swift, /static let strip: CGFloat = 48\n/);
    assert.match(swift, /static let playhead = PolkaColorPair\(light: PolkaRGBA\(0xD2381C\), dark: PolkaRGBA\(0xFF8A70\)\)/);
    assert.match(swift, /static let playheadText = PolkaColorPair\(light: PolkaRGBA\(0xB8301A\)\)/);
    assert.match(swift, /static let viewportFill = PolkaColorPair\(light: PolkaRGBA\(0x141414, alpha: 0\.07\)\)/);
    assert.match(swift, /static let exitSlider = CGSize\(width: 216, height: 44\)\n {4}static let exitSliderHandle: CGFloat = 36\n {4}static let exitSliderTop: CGFloat = 24\n/);
    assert.match(swift, /enum PolkaOpacity \{\n.*\n {4}static let exitSliderRest: Double = 0\.85\n\}/);
    assert.match(swift, /enum PolkaBehavior \{\n.*\n {4}static let exitSliderThreshold: Double = 0\.85\n\}/);
    assert.match(swift, /static let shelfSub = PolkaTextStyle\(family: \.ui, weight: 400, size: 12,/);
    assert.match(light, /--polka-size-strip: 48px;/);
    assert.match(light, /--polka-color-playhead: #D2381C;/);
    assert.match(dark, /--polka-color-playhead: #FF8A70;/);
    assert.match(light, /--polka-size-exit-slider-handle: 36px;\n {2}--polka-size-exit-slider-top: 24px;/);
    assert.match(light, /--polka-opacity-exit-slider-rest: 0\.85;/);
});

// The speed control of 18 December (kit rules, «Скорость (и у нот, и у записи)»): its hold steps faster, at times the kit
// does not give yet (question 1 to Andrei), kept as measures of their own: a measure in ms is a duration in seconds.
test("the hold's times are measures in seconds for the iPad and in ms for the notes page", () => {
    const swift = read(SWIFT_TOKENS);
    const css = read(CSS);
    assert.match(swift, /static let holdDelay: TimeInterval = 0\.4\n/);
    assert.match(swift, /static let holdFastInterval: TimeInterval = 0\.06\n/);
    assert.match(swift, /static let speedPopoverWidth: CGFloat = 430\n/);
    assert.match(css, /--polka-measure-hold-interval: 150ms;/);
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
// The screens built of the kit are held to the same: the piece screen (Workspace/PolkaPiece), the library
// (Workspace/PolkaLibrary), the recording's screen (Workspace/PolkaRecording) and what comes from outside (Workspace/PolkaIntake).
test("the kit's components and the screens built of them take every value from the tokens", () => {
    const generated = new Set(["PolkaTokens.swift", "PolkaIconName.swift", "PolkaValues.swift"]);
    const swiftIn = (folder) => readdirSync(new URL(`${folder}/`, root)).filter((name) => name.endsWith(".swift") && !generated.has(name)).map((name) => `${folder}/${name}`);
    const screens = ["PolkaPiece", "PolkaLibrary", "PolkaRecording", "PolkaIntake"].flatMap((folder) => swiftIn(`src/ipad/App/MotiffLab/Workspace/${folder}`));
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
