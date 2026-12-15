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


// v1.12 plan item 8 and the lead's decisions 6 and the extension (E-marks-1): Night keeps the page a dimmed cream, where the
// colours score.css set on the page in the interface's light inks (`--ink-2`, `--warning`, `--accent`, `--plum`, `--ink`)
// were near the paper's colour, 1.1–2 : 1. Each now reads on the paper of every stand, Daylight, Night and the Slate page:
// text (the phrases' letters and numbers, a draft's labels, chord names, fingering digits, the ossia's name) at WCAG AA,
// 4.5 : 1; notes and other graphics (the selection's band, handles, edges and ticks, the playheads) at 3 : 1 (WCAG 1.4.11).
// Text on a ground of its own (another version's label on the plum tint, a taken приём's number on plum) is measured on
// that ground laid over the paper. The quieter phrase marks (dimmed while another phrase plays, a moved start's ghost, a
// motif's comma, the dot of a phrase worked in, v1.16) recede on purpose: 3 : 1, the lead's decision. Daylight and Slate
// keep their colours.
test("the app's inks on the page read on the paper in Daylight, Night and on the Slate page", () => {
    const tokens = read("design/kit/tokens.css").toString().replace(/\/\*[\s\S]*?\*\//g, "");
    const block = (opening) => {
        const start = tokens.indexOf(opening);
        assert.ok(start >= 0, opening);
        const body = tokens.slice(start + opening.length, tokens.indexOf("}", start));
        return Object.fromEntries([...body.matchAll(/--([a-z0-9-]+):\s*([^;]+);/g)].map((match) => [match[1], match[2].trim()]));
    };
    const light = block(":root {");
    const dark = { ...light, ...block('[data-theme="dark"] {') };
    const stands = { Daylight: light, Night: dark, Slate: { ...dark, ...block('[data-theme="dark"][data-page="slate"] {') } };
    const css = read("src/ipad/App/Web/score.css").toString();
    const inkOf = (selector, property) => {
        const rule = css.split("\n").find((line) => line.startsWith(`${selector} {`));
        assert.ok(rule, `score.css has ${selector}`);
        const ink = new RegExp(`[{;]\\s*${property}:[^;]*?var\\(--([a-z0-9-]+)\\)`).exec(rule)?.[1];
        assert.ok(ink, `${selector} sets its ${property} from a token`);
        return ink;
    };
    const luminance = (value) => {
        const [r, g, b] = parseColour(value).slice(0, 3).map((channel) => channel / 255)
            .map((channel) => (channel <= 0.03928 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4));
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    };
    const contrast = (one, other) => {
        const [high, low] = [luminance(one), luminance(other)].sort((a, b) => b - a);
        return (high + 0.05) / (low + 0.05);
    };
    const text = [
        [".phrase-ink", "color"],
        [".phrase-ink.own", "color"],
        [".phrase-ink.number.selected", "color"],
        ["body[data-phrases-playing] .phrase-ink.number.current", "color"],
        [".phrase-ink.lifted", "color"],
        ["button.perf-marker.place span", "color"],
        ["button.perf-marker.technique.state-left span", "color"],
        [".page g.harm.inferred, .page .chord-legend :is(.legend-name, .legend-caption, .legend-sounds)", "fill"],
        [".page g.fing.suggested", "fill"],
        ["#focus .ossia-frame .overline", "color"],
    ];
    // Text on a ground of its own: [selector, the text's property, the ground's property, the stands it is measured in].
    // Another version's label on the Slate page is the dark interface's own pair (4.35 : 1), which this item leaves as it
    // was: Slate is unchanged (E-marks-1).
    const grounded = [
        ["button.perf-marker span", "color", "background", ["Daylight", "Night"]],
        ["button.perf-marker.technique.state-taken span", "color", "background", ["Daylight", "Night", "Slate"]],
    ];
    const quiet = [
        ["body[data-phrases-playing] .phrase-ink:not(.current)", "color"],
        [".phrase-ink.ghost", "color"],
        [".phrase-ink.comma.motif", "color"],
        [".phrase-ink.number.worked::after", "background"],
    ];
    const graphics = [
        ...quiet,
        ["button.perf-marker.technique.state-left span", "box-shadow"],
        ["button.perf-marker.seam span", "background"],
        ["button.perf-marker.seam.state-left span", "box-shadow"],
        [".page g.note.not-heard", "fill"],
        ["g.note.version-added", "fill"],
        ["div.taken-bar", "background"],
        [".page :is(g.note, g.chord).sel-picked", "fill"],
        [".page g.note.highlight, .page g.rest.highlight", "fill"],
        [".ring", "border"],
        [".page :is(g.note, g.chord).playing, #focus .card-score :is(g.note, g.chord).playing", "fill"],
        [".page g.note.guitar-moved", "fill"],
        [".sel-band", "border"],
        ["button.sel-handle", "border"],
        ["button.sel-handle.dragging", "background"],
        [".sel-beat", "background"],
        [".sel-edge::after", "border"],
        [".sel-edge.hot::after", "background"],
        [".sel-ghost, .sel-add", "border"],
        [".playhead", "background"],
        [".playhead.resting", "background"],
        [".ph-sel", "background"],
        [".ph-sel .knob", "background"],
        ["#focus .ossia-frame", "border"],
    ];
    // Where a moving edge can stop: pale ticks at 45 %, a hint that recedes as in Daylight; cobalt, the paper's.
    assert.match(inkOf(".sel-target", "background"), /^paper-/, ".sel-target takes a paper ink");
    for (const [stand, values] of Object.entries(stands)) {
        const resolve = (name) => {
            const value = values[name];
            const reference = /^var\(--([a-z0-9-]+)\)$/.exec(value ?? "");
            return reference === null ? value : resolve(reference[1]);
        };
        // Daylight and the Slate page keep the interface's own inks on the page (the lead: Daylight stays as it was).
        for (const name of stand === "Night" ? [] : ["ink", "ink-2", "accent", "warning", "plum", "plum-tint"]) {
            assert.equal(resolve(`paper-${name}`), resolve(name), `--paper-${name} is --${name} in ${stand}`);
        }
        for (const [rules, least] of [[text, 4.5], [graphics, 3]]) {
            for (const [selector, property] of rules) {
                const ink = inkOf(selector, property);
                if (!quiet.some(([one]) => one === selector)) assert.match(ink, /^paper-/, `${selector} ${property} takes a paper ink`);
                const ratio = contrast(resolve(ink), resolve("paper"));
                assert.ok(ratio >= least, `${selector} ${property} in --${ink} on the paper, ${stand}: ${ratio.toFixed(2)} : 1, under ${least} : 1`);
            }
        }
        for (const [selector, property, under] of grounded.filter(([, , , measured]) => measured.includes(stand))) {
            const [ink, ground] = [inkOf(selector, property), inkOf(selector, under)];
            for (const one of [ink, ground]) assert.match(one, /^paper(-|$)/, `${selector} takes the paper's --${one}`);
            const ratio = contrast(resolve(ink), mix(resolve("paper"), resolve(ground), 1));
            assert.ok(ratio >= 4.5, `${selector} ${property} in --${ink} on --${ground}, ${stand}: ${ratio.toFixed(2)} : 1, under 4.5 : 1`);
        }
    }
});

// v1.12 plan item 8 (E-insights-9): Insights' filter chips were cut at the stream's margin with no sign that the row
// scrolls. The row runs past the margins to the sheet's edges, which the sheet hands in (one place for them), and the chip
// chosen is scrolled into view, also when the sheet opens again on a filter chosen before.
test("Insights' filter row scrolls to the sheet's edges, the chosen chip in view", () => {
    const stream = read("src/ipad/App/MotiffLab/Insights/InsightsStream.swift").toString();
    const row = stream.slice(stream.indexOf("private func filterRow("), stream.indexOf("private static func chipId("));
    assert.match(row, /ScrollView\(\.horizontal/);
    assert.match(row, /\.padding\(\.leading, -margins\.leading\)\s*\.padding\(\.trailing, -margins\.trailing\)/, "the row runs to the sheet's edges");
    assert.match(row, /\.onAppear \{ row\.scrollTo\(Self\.chipId\(insights\.lens\)/, "the chip chosen before is in view");
    assert.match(row, /\.onChange\(of: insights\.lens\)[\s\S]*?row\.scrollTo\(Self\.chipId\(lens\)/, "the chip chosen is in view");
    const sheet = read("src/ipad/App/MotiffLab/Workspace/InsightsSheet.swift").toString();
    assert.match(sheet, /margins: Self\.margins/, "the sheet hands its margins to the stream");
    assert.match(sheet, /\.padding\(\.leading, Self\.margins\.leading\)\s*\.padding\(\.trailing, Self\.margins\.trailing\)/, "the stream sits in the same margins");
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
    const tempo = read("src/ipad/App/MotiffLab/Playback/TempoControl.swift").toString();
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
    const once = new Set(["Marks/CheckDrawer.swift:−", "Marks/CheckDrawer.swift:+"]);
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
        "Marks/CheckDrawer.swift:−", "Marks/CheckDrawer.swift:+",
        "Platform/PageStepper.swift:stepButton",
        "Playback/MetronomePill.swift:−", "Playback/MetronomePill.swift:+",
        "Playback/TempoControl.swift:stepButton",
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
    assert.deepEqual(["sources.title", "ask.aboutPiece", "settings.all"].map(icon), ["sources", "note", "settings"]);
    for (const path of ["Pdf/PdfMore.swift", "Workspace/RecordingScreen.swift"]) {
        assert.match(swift(path), /MoreItem\(icon: "sources", word: text\["sources\.title"\]/, path);
    }
    assert.match(swift("Sources/SourcesSwitch.swift"), /Icon\(name: "sources"\)\s*Text\(text\["sources\.title"\]\)/);
    assert.match(swift("Workspace/PageViewMenu.swift"), /struct ViewButton[\s\S]*?Icon\(name: "eye"/, "«Вид» is not the mode Navigate's scroll");
    assert.match(swift("Workspace/SelectionActions.swift"), /text\["fingering\.menu"\], image: "ic-fingering"/, "Fingering is not «Руки»");
    // Piece DNA left More for the shelf's piece door «Карта пьесы» in v1.15 (doors), with its own icon still.
    assert.match(swift("Workspace/SelectionActions.swift"), /case \.map: "dna"/, "the map's door draws Piece DNA's icon");
    assert.match(swift("Insights/DnaScreen.swift"), /barButton\("note", text\["ask\.aboutPiece"\]\)/, "the question is the assistant's");
});
