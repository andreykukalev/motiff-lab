// The redesign's shared pieces (0018 sections 13 and 14): the one icon set as the iPad's asset catalogue, the theme's choices
// and the colour helpers the piano roll draws with. The archived web app's half: archive/web/tests/web/design-web.test.mjs.
//   node --test tests/shared   (after a build: the theme and token helpers are the compiled wwwroot/js)

import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { test } from "node:test";

import { CATALOGUE, catalogue, readIcons } from "../../tools/icons/build.mjs";
import { attributesFor, readChoice } from "../../src/shared/wwwroot/js/layout/theme.js";
import { mix, parseColour, withAlpha } from "../../src/shared/wwwroot/js/layout/tokens.js";

const root = new URL("../../", import.meta.url);
const read = (path) => readFileSync(new URL(path, root));



test("the iPad's asset catalogue is what the kit's icons.js gives (node tools/icons/build.mjs)", () => {
    const icons = readIcons();
    assert.ok(Object.keys(icons).length >= 30);
    const files = catalogue(icons);
    for (const [path, content] of Object.entries(files)) {
        assert.equal(read(`${CATALOGUE}/${path}`).toString(), content, path);
    }
    const sets = readdirSync(new URL(`${CATALOGUE}/`, root)).filter((name) => name.endsWith(".imageset"));
    assert.deepEqual(sets.sort(), Object.keys(icons).map((name) => `ic-${name}.imageset`).sort(), "an image set the kit has not got");
});


// #533 sections 5 and 9: an action has the icon that says it. Clear selection is the selection's frame with a cross in it, never
// the cross that closes, in both apps; the pen's tools are different drawings, the same on the iPad, the colour bars the
// highlight the selection menu had (v0.10, finding 31).
test("Clear selection and the pen's tools have icons of their own on the iPad", () => {
    const icons = readIcons();
    for (const name of ["deselect", "pencil", "marker", "highlight", "eraser"]) assert.ok(name in icons, name);
    assert.equal(new Set(["pencil", "marker", "eraser", "pen", "highlight"].map((name) => icons[name])).size, 5, "each tool its own drawing");
    const tools = read("src/ipad/App/MotiffLab/Ink/PenState.swift").toString();
    assert.match(tools, /case \.pencil: "pencil"\s*case \.marker: "marker"\s*case \.colour: "highlight"\s*case \.eraser: "eraser"/);
    const selection = read("src/ipad/App/MotiffLab/Selection/SelectionTools.swift").toString();
    assert.match(selection, /case \.clearSelection: "deselect"/);
});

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


// Andrei, 2026-11-18: the selection menu's Note looked like a speech bubble and read as the assistant. It is a note sheet
// (`memo`), unlike the bubble, the assistant's (the pill's «Ассистент», v0.9 finding 8), and Insights' light bulb
// (`insight`, `search`) and the pages (`pages`, `file`).
test("the selection menu's Note has a note's icon, never the assistant's look", () => {
    const icons = readIcons();
    assert.ok("memo" in icons);
    assert.equal(new Set(["memo", "note", "insight", "search", "pages", "file"].map((name) => icons[name])).size, 6, "each its own drawing");
    const workspace = "src/ipad/App/MotiffLab/Workspace/";
    // The selection's actions are the shelf's since v1.11 (the lead's decision 6), Note and Bookmark in their «Ещё…».
    const file = read(workspace + "SelectionActions.swift").toString();
    const menu = file.slice(file.indexOf("struct SelectionActions"), file.indexOf("struct ClearSelectionButton"));
    assert.match(menu, /Label\(text\["menu\.note"\], image: "ic-memo"\)/);
    assert.doesNotMatch(menu, /"ic-note"|Item\("note"/);
    assert.match(menu, /text\["menu\.note"\], image: "ic-memo"[\s\S]*?text\["menu\.bookmark"\], image: "ic-bookmark"/, "Note before Bookmark, as the kit's menu");
    assert.match(read(workspace + "Pill.swift").toString(), /iconItem\("note", text\["pill\.assistant"\]/, "the bubble is the assistant's");
});

// Andrei's 0.8 test, finding 7 and answer 1: the piano roll's button is the pill's alone, not the top bar's or the
// selection menu's.
test("the piano roll's button is in the pill only", () => {
    const view = (name) => read(`src/ipad/App/MotiffLab/Workspace/${name}.swift`).toString();
    const menu = view("SelectionActions");
    // The pill's drawer button: the roll's, or «Гриф» on a guitar version (v1.9 и-2), which opens in the same drawer.
    assert.match(view("Pill"), /iconItem\(drawer\.icon, text\[drawer\.label\]/);
    assert.match(view("Pill"), /fretboard \? \("fretboard", "bar\.fretboard"\) : \("roll", "bar\.roll"\)/);
    const rollButton = /"roll"|bar\.roll|rollOpen|\(\.roll\)|\[\.roll\]/;
    assert.doesNotMatch(menu.slice(menu.indexOf("struct SelectionActions"), menu.indexOf("struct ClearSelectionButton")), rollButton);
    assert.doesNotMatch(view("SelectionCard"), rollButton);
    assert.doesNotMatch(view("ScoreBar"), rollButton);
    // Nor what the screen hangs under the bar (ScoreScreenBars' `bars`); its transport hands the pill the drawer.
    const bars = view("ScoreScreenBars");
    assert.doesNotMatch(bars.slice(bars.indexOf("func bars("), bars.indexOf("func askAboutPiece(")), rollButton);
});

// Version 1.11 «Спокойный экран», plan item 1 and the lead's decisions 1–3: the top bar holds at most eight targets, each a
// fingertip (`--h-touch`, the kit's minimum hit area): at the right the mode as one button, «Вид» (the page view and the
// layers ⓘ held), «Инструмент», Insights and More, in that order; the layers live in «Вид» alone, so More no longer
// repeats them, and the Circle, Sources and the Contents' icon left the bar (More, the title).
test("the top bar: eight targets at most, each a fingertip, the layers in «Вид» alone", () => {
    const view = (name) => read(`src/ipad/App/MotiffLab/Workspace/${name}.swift`).toString();
    assert.match(view("TopBar"), /\.environment\(\\\.itemReach, CGFloat\.ds\("h-touch"\)\)/, "the bar asks a fingertip of every target");
    const bar = view("ScoreBar");
    const actions = bar.slice(bar.indexOf("private func actions("), bar.indexOf("private var more:"));
    const order = ["ModeGroup(", "ViewButton(", "InstrumentButton(", "text[\"bar.insights\"]", "more"];
    const places = order.map((part) => actions.lastIndexOf(part));
    assert.ok(places.every((place, index) => place > (places[index - 1] ?? -1)), `the actions in the lead's order: ${order.join(", ")}`);
    assert.match(actions, /ViewButton\(menu: pageView[\s\S]*?layers/, "«Вид» holds the layers");
    assert.doesNotMatch(bar, /SourcesButton|toggleExtra|"keysig"|"info"|"pages"|PageViewButton/, "no Sources, ⓘ, Circle or Contents icon in the bar");
    const more = view("MorePanel");
    assert.doesNotMatch(more, /: LayersList|\blayers\n/, "More does not repeat the layers");
    assert.match(more, /text\["reference\.open"\]/, "the Circle is in More");
    for (const name of ["ScoreBar", "TopBar", "PdfScreenBar", "PageViewMenu", "ModeButton", "InstrumentMenu", "RecordingScreen", "FocusBar"]) {
        assert.doesNotMatch(view(name), /(width|height|minWidth|minHeight): 40\b/, `${name}: the bar's sizes are tokens`);
    }
    // E-bar-6: with a larger Dynamic Type the row grows with its words instead of letting them run over the page.
    for (const name of ["TopBar", "FocusBar"]) {
        assert.doesNotMatch(view(name), /\.frame\(height: CGFloat\.ds\("h-(touch|control)"\)\)/, `${name}: the row and its words grow with the text`);
    }
    // E-bar-10: the fingertip is the bar's items' own; a popover under one keeps its rows' size.
    const platform = (name) => read(`src/ipad/App/MotiffLab/Platform/${name}.swift`).toString();
    assert.match(platform("ItemReach"), /func stripPopover[\s\S]*?\.environment\(\\\.itemReach, 0\)/, "a strip's popover leaves the reach behind");
    const sources = read("src/ipad/App/MotiffLab/Sources/SourcesSwitch.swift").toString();
    for (const [name, code] of [...["ScoreBar", "TopBar", "PdfScreenBar", "PageViewMenu", "ModeButton", "InstrumentMenu", "RecordingScreen"].map((name) => [name, view(name)]), ["SourcesSwitch", sources]]) {
        assert.doesNotMatch(code, /\.popover\(/, `${name}: a popover under the bar goes through stripPopover`);
    }
    // The shelf's tempo popover leaves the shelf's reach behind the same way, with no reset of its own.
    const tempo = read("src/ipad/App/MotiffLab/Playback/Tempo.swift").toString();
    assert.match(tempo, /func tempoPopover[\s\S]*?stripPopover\(isPresented:/, "the tempo's popover is a strip's popover");
    assert.doesNotMatch(tempo, /\\\.itemReach/, "the tempo resets no reach by hand");
    // E-bar-8: «Вид»'s menu is the button's own, so a bar laid out again closes it, as the mode's and «Инструмент»'s.
    assert.match(view("PageViewMenu"), /struct ViewButton[\s\S]*?@State private var open = false/);
    assert.doesNotMatch(view("ScoreBar") + read("src/ipad/App/MotiffLab/Workspace/PdfScreen.swift").toString(), /viewOpen|pageViewOpen/);
    // One checked menu row for the mode's menu and the switch of views' menu.
    assert.match(view("ModeButton"), /CheckedMenuRow\(/);
    assert.match(sources, /CheckedMenuRow\(/);
});

// Andrei's answer 15 of 1.4 (2026-11-26 10:16 UTC, built in 1.5): a − or + that steps a number repeats while held, faster
// the longer it is held, as the platform's steppers do (SwiftUI's `buttonRepeatBehavior`), so a place of a 300-bar piece is
// not 300 taps; each is off at its bound, which ends a hold there. Every button whose label is a − or + on the iPad, and
// every `stepButton` that draws one: the counters of a draft's place's length and of the PDF's pages (`PageStepper`), the
// tempo's pace and the metronome's beats a minute. The roll's zoom steps are icons, no number.
test("every − and + that steps a number on the iPad steps on while held, off at its bound", () => {
    const app = new URL("src/ipad/App/MotiffLab/", root);
    // Each step of a note's value in Check is a correction that engraves the score again: a hold would queue many and
    // could overshoot the bound music-core answers after, so these step once a press.
    const once = new Set(["Marks/Check.swift:−", "Marks/Check.swift:+"]);
    const found = [];
    for (const name of readdirSync(app, { recursive: true }).filter((file) => file.endsWith(".swift")).sort()) {
        const source = readFileSync(new URL(name, app)).toString();
        for (const site of source.matchAll(/Button\("[−+]"\)|Text\("[−+]"\)|func stepButton\(/g)) {
            const after = site.index + site[0].length;
            const closes = source.indexOf("\n    }\n", after);
            const nextButton = source.slice(after).search(/\bButton\b/);
            const end = site[0].startsWith("func") || nextButton < 0 ? closes : Math.min(closes, after + nextButton);
            const button = source.slice(site.index, end);
            const line = source.slice(0, site.index).split("\n").length;
            const id = `${name}:${site[0].startsWith("func") ? "stepButton" : site[0].slice(-3, -2)}`;
            found.push(id);
            if (once.has(id)) assert.doesNotMatch(button, /\.buttonRepeatBehavior/, `${name}:${line} steps once a press`);
            else assert.match(button, /\.buttonRepeatBehavior\(\.enabled\)/, `${name}:${line} repeats while held`);
            assert.match(button, /\.disabled\(/, `${name}:${line} is off at its bound`);
        }
    }
    assert.deepEqual(found, [
        "Marks/Check.swift:−", "Marks/Check.swift:+",
        "Platform/PageStepper.swift:stepButton",
        "Playback/Metronome.swift:−", "Playback/Metronome.swift:+",
        "Playback/Tempo.swift:stepButton",
    ], "the scan finds every stepper; a new one is listed here");
});

// v1.11 plan item 4: one icon to one meaning. Before it «Вид» drew the mode Navigate's `scroll`, Piece DNA and Settings
// the tempo's `dial`, Sources the microphone or the layers, Fingering the hands of «Руки», the question about the piece
// Insights' icon, and Insights a magnifier like Search's.
test("the iPad's controls that meant different things draw different icons", () => {
    const icons = readIcons();
    const names = ["insight", "search", "note", "dna", "settings", "dial", "sources", "mic", "layers", "fingering", "hands", "eye", "scroll"];
    assert.equal(new Set(names.map((name) => icons[name])).size, names.length, "each its own drawing");
    const swift = (path) => read(`src/ipad/App/MotiffLab/${path}`).toString();
    const more = swift("Workspace/MorePanel.swift");
    const icon = (word) => new RegExp(String.raw`MoreItem\(icon: "(\w+)", word: text\["${word.replace(".", "\\.")}"\]`).exec(more)?.[1];
    assert.deepEqual(["sources.title", "dna.title", "ask.aboutPiece", "settings.all"].map(icon), ["sources", "dna", "note", "settings"]);
    for (const path of ["Pdf/PdfMore.swift", "Workspace/RecordingScreen.swift"]) {
        assert.match(swift(path), /MoreItem\(icon: "sources", word: text\["sources\.title"\]/, path);
    }
    assert.match(swift("Sources/SourcesSwitch.swift"), /Icon\(name: "sources"\)\s*Text\(text\["sources\.title"\]\)/);
    assert.match(swift("Workspace/PageViewMenu.swift"), /struct ViewButton[\s\S]*?Icon\(name: "eye"/, "«Вид» is not the mode Navigate's scroll");
    assert.match(swift("Workspace/SelectionActions.swift"), /case \.fingering: "fingering"/, "Fingering is not «Руки»");
    assert.match(swift("Insights/DnaScreen.swift"), /barButton\("note", text\["ask\.aboutPiece"\]\)/, "the question is the assistant's");
});
