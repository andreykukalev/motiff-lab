// The kit «Полка» in code (0041): the typed Swift tokens, the notes page's CSS and the icon catalogue are what
// tools/polka/build.mjs makes of design/polka, the faces the text styles name are bundled with their licences, and the
// components take every value from the tokens.
//   node --test tests/shared   (node tools/polka/build.mjs rewrites the generated files)

import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join, relative } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

import { CATALOGUE, COLOURED_ICONS, CSS, FACES, FONTS, HOLDS, MEASURES, NAMESPACE, SIGNS, SIGN_NAMESPACE, SWIFT_MEASURES, SWIFT_TOKEN_FILES, TOKENS, behaviourType, heldTokens, outputs, readIcons, readJson, readSigns, resolve, swiftName, familyOf } from "../../tools/polka/build.mjs";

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

test("every one of the kit's 126 icons is a vector image set under its namespace, without the drawing's metadata", () => {
    const icons = readIcons();
    assert.equal(Object.keys(icons).length, 126);
    const namespace = JSON.parse(read(`${CATALOGUE}/${NAMESPACE}/Contents.json`));
    assert.equal(namespace.properties["provides-namespace"], true);
    for (const name of Object.keys(icons)) {
        const set = JSON.parse(read(`${CATALOGUE}/${NAMESPACE}/${name}.imageset/Contents.json`));
        assert.equal(set.properties["preserves-vector-representation"], true, name);
        const svg = read(`${CATALOGUE}/${NAMESPACE}/${name}.imageset/${set.images[0].filename}`);
        // The stack's two signs keep their own colours, the plate the token's and the mark on it another (kit rules, «Знаки стопки»).
        const own = COLOURED_ICONS[name];
        assert.equal(set.properties["template-rendering-intent"], own ? "original" : "template", name);
        if (own) {
            const colours = new Set([...svg.matchAll(/#[0-9A-F]{6}/g)].map(([colour]) => colour));
            assert.ok(colours.has(readJson(TOKENS).color[own].$value) && colours.size === 2, name);
        }
        assert.doesNotMatch(svg, /<metadata|c2pa|currentColor/, name);
    }
});

// The signs the canvas draws that the kit's icons lack (B-70's gestures, B-102's «Игра с листа»): each names its source,
// is drawn on its own grid in black only, and is a vector template under its own namespace, never among the kit's icons.
test("every sign of the canvas says where it is drawn and is a vector template beside the kit's icons", () => {
    const signs = readSigns();
    assert.ok(Object.keys(signs).length > 0);
    const icons = readIcons();
    for (const [name, sign] of Object.entries(readJson(SIGNS)).filter(([key]) => !key.startsWith("$"))) {
        assert.ok(sign.$source?.startsWith("canvas "), name);
        assert.equal(name in icons, false, `${name} is a kit icon now: use it`);
        assert.doesNotMatch(sign.drawing, /#(?!000000)[0-9A-Fa-f]{6}|rgba?\(|currentColor/, `${name}: black only, the app tints it`);
        const set = JSON.parse(read(`${CATALOGUE}/${SIGN_NAMESPACE}/${name}.imageset/Contents.json`));
        assert.equal(set.properties["preserves-vector-representation"], true, name);
        assert.equal(set.properties["template-rendering-intent"], "template", name);
        assert.match(read(`${CATALOGUE}/${SIGN_NAMESPACE}/${name}.imageset/${name}.svg`), new RegExp(`viewBox="${sign.viewBox}"`), name);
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

// The kit of 15 December (kit rules, «Нажатие и включение», «Размеры, которых не было в таблице»): the states name other
// tokens, and the sizes the canvas alone gave are tokens now.
test("the pressed and on states are the tokens they name, in both themes", () => {
    const tokens = readJson(TOKENS);
    assert.equal(resolve(tokens, "{color.dark.text-2}"), tokens.color.dark["text-2"].$value);
    assert.throws(() => resolve(tokens, "{color.none}"), /no token/);
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const css = read(CSS);
    const [light, dark] = css.split(':root[data-polka-theme="dark"]');
    assert.match(swift, /static let statePrimaryPressed = PolkaColorPair\(light: PolkaRGBA\(0x3F3B34\), dark: PolkaRGBA\(0xD8D1C3\)\)/);
    assert.match(swift, /static let stateToggleOn = PolkaColorPair\(light: PolkaRGBA\(0xA87820\), dark: PolkaRGBA\(0xC99A3C\)\)/);
    assert.match(swift, /static let stateToggleThumb = PolkaColorPair\(light: PolkaRGBA\(0xFFFFFF\), dark: PolkaRGBA\(0xFFFFFF\)\)/);
    assert.match(light, /--polka-color-state-play-pressed: #A87820;/);
    assert.match(dark, /--polka-color-state-play-pressed: #C99A3C;/);
    assert.doesNotMatch(css, /\{color\./, "no reference is left unresolved");
});

// The kit of 24 December, revision 168 (kit rules, «Белая страница и тёплая бумага»; #1284): the page is white in both
// themes, so the pens and the markers laid on it have one value.
test("the page, the pens and the markers are the same in both themes", () => {
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const [light, dark] = read(CSS).split(':root[data-polka-theme="dark"]');
    assert.match(swift, /static let page = PolkaColorPair\(light: PolkaRGBA\(0xFFFFFF\)\)/);
    assert.match(swift, /static let graphite = PolkaRGBA\(0x555A63\)/);
    assert.match(light, /--polka-color-page: #FFFFFF;/);
    assert.match(light, /--polka-color-pen-graphite: #555A63;/);
    assert.doesNotMatch(dark, /--polka-color-(page|pen-|marker)/);
});

test("the sizes the kit gives as tokens come from tokens.json, and no measure repeats one", () => {
    const tokens = readJson(TOKENS);
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const css = read(CSS);
    assert.match(swift, /static let segmentGroup: CGFloat = 52\n/);
    assert.match(swift, /static let segment: CGFloat = 44\n/);
    assert.match(swift, /static let placeSwatch = CGSize\(width: 12, height: 20\)/);
    assert.match(swift, /static let guessDash: \[CGFloat\] = \[8, 5\]\n {4}static let guessDashCap: CGLineCap = \.butt/);
    assert.match(swift, /static let shelfPortrait: CGFloat = 152\n/);
    assert.match(swift, /static let panelWidthNarrow: CGFloat = 320\n/);
    assert.match(swift, /static let notesWidthMin = PolkaMillimetres\(90\)\n/, "a length of the glass, not of points");
    assert.doesNotMatch(css, /notes-width-min/);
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
// and 9): the red cursor has its colours, and the slider's parts, its opacity and its
// threshold are tokens, written for the iPad and the notes page.
test("the strip, the cursor and the sight-reading slider of 17 December are the kit's tokens", () => {
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const css = read(CSS);
    const [light, dark] = css.split(':root[data-polka-theme="dark"]');
    assert.match(swift, /static let playhead = PolkaColorPair\(light: PolkaRGBA\(0xD2381C\), dark: PolkaRGBA\(0xFF8A70\)\)/);
    assert.match(swift, /static let playheadText = PolkaColorPair\(light: PolkaRGBA\(0xB8301A\)\)/);
    assert.match(swift, /static let viewportFill = PolkaColorPair\(light: PolkaRGBA\(0x141414, alpha: 0\.07\)\)/);
    assert.match(swift, /static let exitSlider = CGSize\(width: 216, height: 44\)\n {4}static let exitSliderHandle: CGFloat = 36\n {4}static let exitSliderTop: CGFloat = 24\n/);
    assert.match(swift, /enum PolkaOpacity \{\n.*\n {4}static let exitSliderRest: Double = 0\.85\n\}/);
    assert.match(swift, /enum PolkaBehavior \{\n.*\n {4}static let exitSliderThreshold: Double = 0\.85\n/);
    assert.match(swift, /static let shelfSub = PolkaTextStyle\(family: \.ui, weight: 400, size: 12,/);
    assert.match(light, /--polka-color-playhead: #D2381C;/);
    assert.match(dark, /--polka-color-playhead: #FF8A70;/);
    assert.match(light, /--polka-size-exit-slider-handle: 36px;\n {2}--polka-size-exit-slider-top: 24px;/);
    assert.match(light, /--polka-opacity-exit-slider-rest: 0\.85;/);
});

// The speed control's tokens of 18 December (Andrei's answers 1, 3, 5 and 7 on the kit rules' «Скорость (и у нот, и у
// записи)»): the hold's times and the speed's step are behaviour (a duration in seconds, the metronome's marks a word since 29 December), the
// popover's width and the slider's parts sizes, the big value and the presets text styles; the measures that stood in
// for them are gone.
test("the speed's hold, step, popover, slider and styles are the kit's tokens, no longer measures", () => {
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const css = read(CSS);
    assert.match(swift, /static let repeatDelay: TimeInterval = 0\.4\n/);
    assert.match(swift, /static let repeatInterval: TimeInterval = 0\.15\n/);
    assert.match(swift, /static let repeatFastAfter: TimeInterval = 1\.5\n/);
    assert.match(swift, /static let repeatIntervalFast: TimeInterval = 0\.08\n/);
    assert.match(swift, /static let speedStep: String = "metronome"\n/);
    assert.match(swift, /static let speedPopover: CGFloat = 470\n/);
    assert.match(swift, /static let sliderTrack: CGFloat = 6\n {4}static let sliderThumb: CGFloat = 28\n {4}static let sliderTick: CGFloat = 5\n/);
    assert.match(swift, /static let sliderTickMajor: CGFloat = 10\n {4}static let sliderTickWidth: CGFloat = 1\.5\n {4}static let sliderHeight: CGFloat = 60\n/);
    assert.match(swift, /static let speedValue = PolkaTextStyle\(family: \.ui, weight: 700, size: 26,/);
    assert.match(swift, /static let preset = PolkaTextStyle\(family: \.ui, weight: 600, size: 14\.5,/);
    assert.match(css, /--polka-size-slider-tick-major: 10px;/);
    assert.match(css, /--polka-type-preset: 600 14\.5px\/1 var\(--polka-font-ui\);/);
    const measures = readJson(MEASURES);
    for (const gone of ["speed-popover-width", "hold-delay", "hold-interval", "hold-fast-after", "hold-fast-interval", "slider-track", "slider-thumb"]) {
        assert.equal(gone in measures, false, `${gone} is a token now`);
    }
});

// A behaviour number's Swift type is declared by its name (WHOLE_BEHAVIOURS), not guessed from how its value is
// written: a fraction written as 1 stays a Double, a count is an Int, and a count that is no whole number stops the build.
test("a behaviour number is an Int only where it is declared a count, whatever its value looks like", () => {
    assert.equal(behaviourType("exit-slider-threshold", { $type: "number", $value: 1 }), "Double = 1");
    assert.equal(behaviourType("exit-slider-threshold", { $type: "number", $value: 0.85 }), "Double = 0.85");
    assert.equal(behaviourType("tempo-fine-step", { $type: "number", $value: 1 }), "Int = 1");
    assert.equal(behaviourType("speed-step", { $type: "number", $value: "metronome" }), 'String = "metronome"', "a step told in a word");
    assert.throws(() => behaviourType("tempo-fine-step", { $type: "number", $value: 5.5 }), /counts whole things/);
    assert.equal(behaviourType("repeat-delay", { $type: "duration", $value: "400ms" }), "TimeInterval = 0.4");
    assert.equal(behaviourType("fall-ahead-min", { $type: "duration", $value: "4s" }), "TimeInterval = 4");
    assert.equal(behaviourType("scrollbar-linger", { $value: "1000ms" }), "TimeInterval = 1", "a time the kit gives no type");
    assert.equal(behaviourType("tempo-presets", { $value: [0.25, 0.5, 1] }), "[Double] = [0.25, 0.5, 1]");
    assert.equal(behaviourType("touch-slop", { $type: "dimension", $value: "24px" }), "CGFloat = 24");
});

test("a held token keeps the app's value and its reason, and the kit's file its own", () => {
    const tokens = { size: { topbar: { $value: "64px" }, cue: { $value: { height: "48px", border: "2px" } } } };
    const held = heldTokens(tokens, { "size.topbar": { $value: "52px", $source: "1.29", $until: "05" }, "size.cue": { $value: { height: "44px" }, $source: "1.29" } });
    assert.deepEqual(held.size, { topbar: { $value: "52px", $description: "1.29; until 05" }, cue: { $value: { height: "44px", border: "2px" }, $description: "1.29" } });
    assert.equal(tokens.size.topbar.$value, "64px");
    assert.throws(() => heldTokens(tokens, { "size.gone": { $value: "1px" } }), /no token size\.gone/);
    assert.throws(() => heldTokens(tokens, { "size.topbar": { $value: "64px" } }), /the kit's own value now/);
    for (const [path, hold] of Object.entries(readJson(HOLDS)).filter(([path]) => !path.startsWith("$"))) assert.ok(hold.$source?.length > 0, path);
});

test("every face a text style names is bundled with its family's licence and registered in Info.plist", () => {
    const tokens = readJson(TOKENS);
    const faces = readJson(FACES).faces;
    for (const [name, style] of Object.entries(tokens.typography).filter(([name]) => !name.startsWith("$"))) {
        const family = familyOf(style);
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
    const generated = new Set(["PolkaTokens.swift", "PolkaTypeTokens.swift", "PolkaSizeTokens.swift", "PolkaMeasures.swift", "PolkaPdfMeasures.swift", "PolkaStylusMeasures.swift", "PolkaLaneMeasures.swift", "PolkaSigninMeasures.swift", "PolkaLibraryMeasures.swift", "PolkaAssistantMeasures.swift", "PolkaTouchMeasures.swift", "PolkaMapMeasures.swift", "PolkaTempoMeasures.swift", "PolkaCountMeasures.swift", "PolkaMessageMeasures.swift", "PolkaBarMeasures.swift", "PolkaBookmarkMeasures.swift", "PolkaMarginMeasures.swift", "PolkaShelfMeasures.swift", "PolkaHelpMeasures.swift", "PolkaFormMeasures.swift", "PolkaToolMeasures.swift", "PolkaTakeMeasures.swift", "PolkaStackMeasures.swift", "PolkaRecordMeasures.swift", "PolkaCompareMeasures.swift", "PolkaIconName.swift", "PolkaValues.swift"]);
    const swiftIn = (folder) => readdirSync(new URL(`${folder}/`, root)).filter((name) => name.endsWith(".swift") && !generated.has(name)).map((name) => `${folder}/${name}`);
    const screens = ["PolkaPiece", "PolkaShared", "PolkaLibrary", "PolkaRecording", "PolkaIntake"].flatMap((folder) => swiftIn(`src/ipad/App/MotiffLab/Workspace/${folder}`));
    const sources = [...swiftIn(kit), ...screens];
    assert.ok(sources.length > 20);
    for (const name of sources) {
        let code = read(name).replace(/"""[^]*?"""/g, "").replace(/\/\/.*$/gm, "").replace(/"(?:[^"\\]|\\.)*"/g, '""');
        // What the screens share counts too (the children of a layout, how many names are shown), each count named.
        if (name.includes("/PolkaShared/")) code = code.replace(/static let .*$/gm, "").replace(/\[[\d, ]+\]/g, "[]");
        for (const match of code.matchAll(/(?<![\w.])\d+(?:\.\d+)?(?![\w.])/g)) {
            assert.ok(["0", "1", "2"].includes(match[0]), `${name}: ${match[0]} at ${code.slice(0, match.index).split("\n").length}`);
        }
        assert.doesNotMatch(code, /Color\(red|UIColor\(red|0x[0-9A-Fa-f]|\.system\(size|Font\.system|\.font\(\.(?:body|title|headline|caption)/, name);
    }
    assert.ok(existsSync(new URL(`${kit}/PolkaTokens.swift`, root)));
});

// One look in every window (Andrei, 31 December): what a window, a panel, a menu and a list lie on is the table PolkaSurface.swift, so
// nothing else takes the tones and the shadows of a surface. What still does is counted here: a count only goes down, as its place
// moves to the table.
test("no screen draws the ground or the shadow of a window, a panel or a menu itself", () => {
    const app = "src/ipad/App/MotiffLab";
    const table = `${kit}/PolkaSurface.swift`;
    const own = {
        [`${kit}/PolkaWindow.swift`]: 1, // a window over the notes while it is pulled down
        [`${app}/Workspace/PolkaLibrary/PolkaLibraryScreen.swift`]: 1, // its column over the list
        [`${app}/Workspace/PolkaPiece/PolkaWholeSections.swift`]: 1, // the lens over the whole piece
    };
    const made = new Set([table, ...SWIFT_TOKEN_FILES]);
    const drawn = {};
    for (const name of [...filesUnder(kit), ...filesUnder(`${app}/Workspace`)]) {
        if (!name.endsWith(".swift") || made.has(name) || name.includes("/PolkaGallery")) continue;
        const code = read(name).replace(/\/\/.*$/gm, "");
        const count = [...code.matchAll(/PolkaShadow\.(?:popover|dialog)\b|\.presentationBackground\b/g)].length;
        if (count > 0) drawn[name] = count;
    }
    assert.deepEqual(drawn, own, "take the surface from PolkaSurface (.polkaSurface), or lower the count of what moved to it");
    assert.match(read(table), /static let window = [^]*static let panel = [^]*static let popover = /);
});

// The kit of 21 December, revision 52 (kit rules, «Лист на пюпитре» and «Весь холст в виде «Лист на пюпитре»»): the light
// shelf's sizes and its colour, which names the paper and so takes the paper's dark value («та же полка ночью»); the
// place's fill at 0.12; the open strip's height; and a part of a size that names a colour (the cue's border) is that colour's variable on the page,
// which follows the theme.
test("the light shelf, the place's fill and the cue of revision 52 are the kit's tokens, an alias dark as its target", () => {
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const css = read(CSS);
    const [light, dark] = css.split(':root[data-polka-theme="dark"]');
    assert.match(swift, /static let shelf = PolkaColorPair\(light: PolkaRGBA\(0xF8F1EA\), dark: PolkaRGBA\(0x26201B\)\)/);
    assert.match(swift, /static let band = PolkaColorPair\(light: PolkaRGBA\(0xE3B65B, alpha: 0\.12\), dark: PolkaRGBA\(0xE3B65B, alpha: 0\.2\)\)/);
    assert.match(swift, /static let shelf: CGFloat = 88\n/);
    assert.match(swift, /static let strip: CGFloat = 96\n/);
    assert.match(swift, /static let stripRest: CGFloat = 32\n/);
    assert.match(swift, /static let reach: CGFloat = 60\n/);
    const measures = read(SWIFT_MEASURES);
    assert.doesNotMatch(measures, /stripBeforePupitr|stripTrack\b|stripViewport/, "the strip of before «Лист на пюпитре» is gone");
    assert.match(swift, /static let cueHeight: CGFloat = 48\n {4}static let cueRadius: CGFloat = 24\n {4}static let cueBorder: CGFloat = 2\n {4}static let cueMarkWidth: CGFloat = 3\n/);
    assert.doesNotMatch(swift, /cueBorderColor|cueMarkColor/, "the cue's colour is color.playhead, read by its own name");
    assert.match(light, /--polka-color-shelf: #F8F1EA;/);
    assert.match(dark, /--polka-color-shelf: #26201B;/);
    assert.match(light, /--polka-color-band: rgba\(227,\s*182,\s*91,\s*0\.12\);/);
    assert.match(light, /--polka-size-strip: 96px;/);
    assert.match(light, /--polka-size-cue-border-color: var\(--polka-color-playhead\);/);
});

// The kit of 22 December (tokens of 13:03Z with rules revision 101, and revision 103's two dark values): the assistant's
// question bubble and «Прочтение» with their dark pairs, its answer's and source tags' styles, the fact's basis tag, the
// «не хватает» line, the page number, own finger digits and an own long name in hand.
test("the tokens of 22 December, revision 103, are the kit's tokens, the assistant's two colours with their dark values", () => {
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const [light, dark] = read(CSS).split(':root[data-polka-theme="dark"]');
    assert.match(swift, /static let questionBubble = PolkaColorPair\(light: PolkaRGBA\(0xF4D696\), dark: PolkaRGBA\(0x5E4919\)\)/);
    assert.match(swift, /static let sourceReading = PolkaColorPair\(light: PolkaRGBA\(0x8A6420\), dark: PolkaRGBA\(0xE3B65B\)\)/);
    assert.match(swift, /static let handDigit = PolkaTextStyle\(family: \.hand, weight: 600, size: 21,/);
    assert.match(swift, /static let handPlaceLong = PolkaTextStyle\(family: \.hand, weight: 600, size: 20, lineHeight: 0\.85,/);
    assert.match(swift, /static let pageNumber = PolkaTextStyle\(family: \.ui, weight: 400, size: 14,/);
    assert.match(swift, /static let answerLead = PolkaTextStyle\(family: \.ui, weight: 600, size: 16, lineHeight: 1\.38,/);
    assert.match(swift, /static let sourceTag = PolkaTextStyle\(family: \.ui, weight: 600, size: 13,/);
    assert.match(swift, /static let basisTagHeight: CGFloat = 30\n {4}static let basisTagRadius: CGFloat = 15\n/);
    assert.match(swift, /static let basisTagHit: CGFloat = 44\n/);
    assert.match(light, /--polka-color-question-bubble: #F4D696;/);
    assert.match(dark, /--polka-color-question-bubble: #5E4919;/);
    assert.match(light, /--polka-color-source-reading: #8A6420;/);
    assert.match(dark, /--polka-color-source-reading: #E3B65B;/);
});

// The kit of 23 December, evening, revision 143 (kit rules, «Полка „Место в центре“, PDF и скрытие панелей»): the sound is
// a target like the others, the place in the middle has its one width (1 January 2027), and what a touch of empty paper is measured by
// (the paper's margin, the zones that take a touch first) is named for the app and the page, how far a finger may slip for the
// app alone, as every `behavior` token.
test("the tokens of 23 December, revision 143, are the kit's tokens: the place in the middle and the empty paper", () => {
    const swift = SWIFT_TOKEN_FILES.map(read).join("");
    const css = read(CSS);
    const sizes = { play: 60, shelfPlace: 232, shelfStep: 44, shelfHand: 45, shelfTempoStep: 42, shelfTempo: 92,
        paperMargin: 44, hitPlaceEdge: 48, hitCursor: 24, hitStaff: 14, hitNotehead: 22 };
    for (const [name, value] of Object.entries(sizes)) assert.match(swift, new RegExp(`static let ${name}: CGFloat = ${value}\\n`), name);
    assert.match(swift, /static let panels: TimeInterval = 0\.36\n/);
    assert.match(swift, /static let touchSlop: CGFloat = 24\n/);
    assert.match(css, /--polka-size-hit-place-edge: 48px;/);
});

// The kit of 1 January 2027 (kit rules, «Шесть правил вида»): one warm tone, white under what is pressed, `on` for what is on, open or
// chosen. The kit keeps the names of before as aliases for its own sheets; the code says what a thing is by the new ones.
test("the code names the tones of 1 January 2027, and the plate of what is on is dark in the dark theme", () => {
    assert.match(SWIFT_TOKEN_FILES.map(read).join(""), /static let on = PolkaColorPair\(light: PolkaRGBA\(0xF4D696\), dark: PolkaRGBA\(0x5E4919\)\)/);
    const made = new Set([...SWIFT_TOKEN_FILES, CSS]);
    const before = /PolkaColor\.(?:surface2|surface3|surfaceSelected|side|hair|borderSoft|brass|contextChip|questionBubble|ground|window|shelf|onBrass)\b|--polka-color-(?:surface-2|surface-3|surface-selected|side|hair|border-soft|brass|context-chip|question-bubble|ground|window|shelf|on-brass)\)/;
    for (const path of [...filesUnder("src/ipad/App/MotiffLab"), ...filesUnder("src/ipad/App/Web"), ...filesUnder("src/ipad/Internal")]) {
        if (/\.(?:swift|css)$/.test(path) && !made.has(path)) assert.doesNotMatch(read(path), before, path);
    }
});

// The chosen place is marked by `band` on the notes, and nothing else is (kit rules, «Шесть правил вида», 4).
test("only the chosen place on the notes takes the place's fill", () => {
    const marks = ["PolkaPiece/PolkaWholeMarks", "PolkaRecording/PolkaWaveMarks", "PolkaLibrary/PolkaLibraryCardFacts"]
        .map((name) => `src/ipad/App/MotiffLab/Workspace/${name}.swift`); // the whole piece, the wave, the words a search found
    const taken = filesUnder("src/ipad/App/MotiffLab").filter((path) => path.endsWith(".swift") && !SWIFT_TOKEN_FILES.includes(path) && /PolkaColor\.band\b/.test(read(path)));
    assert.deepEqual(taken.sort(), marks.sort());
});
