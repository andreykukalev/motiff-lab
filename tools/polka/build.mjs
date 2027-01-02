// The kit «Полка» in code (0041). Sources: design/polka/tokens.json (DTCG, Andrei's), the measures the kit's rules or the
// canvas state that tokens.json has no token for (kit-measures.json beside this file, each a size with its source; a
// measure moves into tokens.json when the kit gets it), the faces the app carries (faces.json), the 126 icons of
// design/polka/icons, the signs the canvas draws that the icons lack (canvas-signs.json, each with its source) and the
// tokens and icons the app builds with otherwise than the kit has them (token-holds.json, each with its reason). This
// writes
//   src/ipad/App/MotiffLab/Platform/Polka/PolkaTokens.swift    the typed tokens the iPad's SwiftUI reads: the colours,
//   …/PolkaTypeTokens.swift and …/PolkaSizeTokens.swift        the families and text styles, and the sizes and the rest
//   src/ipad/App/MotiffLab/Platform/Polka/PolkaMeasures.swift  the kit's measures that are no tokens yet, the same way,
//   …/PolkaPdfMeasures.swift, …/PolkaStylusMeasures.swift,     and those of a PDF's screens (`pdf-…`), of the stylus (`stylus-…`)
//   …/PolkaLaneMeasures.swift, …/PolkaSigninMeasures.swift,   of the falling notes (`lane-…`), the account's windows (`signin-…`),
//   …/PolkaLibraryMeasures.swift, …/PolkaAssistantMeasures.swift, the library (`library-…`), the assistant (`assistant-…`)
//   …/PolkaTouchMeasures.swift, …/PolkaBarMeasures.swift      a touch (`touch-…`), the bars over the screens (`bar-…`)
//   …/PolkaMapMeasures.swift                                   the map of the piece (`map-…`)
//   …/PolkaTempoMeasures.swift                                the tempo's window (`tempo-…`)
//   …/PolkaCountMeasures.swift                                the count and the beats' dots (`count-…`)
//   …/PolkaMessageMeasures.swift                              a message (`message-…`)
//   …/PolkaShelfMeasures.swift                                the piece screens' shelf (`shelf-…`)
//   …/PolkaHelpMeasures.swift, …/PolkaFormMeasures.swift      and the reading help (`help-…`) the windows' forms (`form-…`)
//   …/PolkaRecordMeasures.swift                               the recording's screen (`record-…`)
//   …/PolkaToolMeasures.swift, …/PolkaTakeMeasures.swift      the cards of «Инструменты» (`tool-…`), recording oneself (`take-…`)
//   …/PolkaStackMeasures.swift, …/PolkaCompareMeasures.swift  the list of the stack (`stack-…`), two places compared (`compare-…`)
//   src/ipad/App/MotiffLab/Platform/Polka/PolkaIconName.swift  the icons' and the canvas's signs' names
//   src/ipad/App/MotiffLab/PolkaIcons.xcassets                 one vector image per icon and sign, a template the app tints
//   src/ipad/App/Web/polka-tokens.css                          the same values as CSS custom properties for the notes page
// Run after a new version of the kit:   node tools/polka/build.mjs
// tests/shared/polka-kit.test.mjs fails when a written file is not what this gives.

import { mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../../", import.meta.url));

export const TOKENS = "design/polka/tokens.json";
export const MEASURES = "tools/polka/kit-measures.json";
export const HOLDS = "tools/polka/token-holds.json";
export const FACES = "tools/polka/faces.json";
/** Where the faces lie in the repository and, as a folder of the same name, at the app bundle's top. */
export const FONTS = "src/ipad/App/PolkaFonts";
export const ICONS = "design/polka/icons";
export const SIGNS = "tools/polka/canvas-signs.json";
/** The typed tokens in three files by what they are, so none outgrows the size the quality checks allow a file: the colours, */
export const SWIFT_TOKENS = "src/ipad/App/MotiffLab/Platform/Polka/PolkaTokens.swift";
/** the families and the text styles, */
export const SWIFT_TYPE_TOKENS = "src/ipad/App/MotiffLab/Platform/Polka/PolkaTypeTokens.swift";
/** and the spacing, radii, sizes, shadows, durations, opacities and behaviour. */
export const SWIFT_SIZE_TOKENS = "src/ipad/App/MotiffLab/Platform/Polka/PolkaSizeTokens.swift";
/** All three. */
export const SWIFT_TOKEN_FILES = [SWIFT_TOKENS, SWIFT_TYPE_TOKENS, SWIFT_SIZE_TOKENS];
/** The measures apart from the tokens, so neither file outgrows the size the quality checks allow a file. */
export const SWIFT_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaMeasures.swift";
/** and those of a PDF's screens, which `pdf-` begins the name of. */
export const SWIFT_PDF_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaPdfMeasures.swift";
/** and those of the stylus, `stylus-`. */
export const SWIFT_STYLUS_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaStylusMeasures.swift";
/** and those of the falling notes, `lane-`, */
export const SWIFT_LANE_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaLaneMeasures.swift";
/** the account's windows, `signin-`, */
export const SWIFT_SIGNIN_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaSigninMeasures.swift";
/** the library's, `library-`, */
export const SWIFT_LIBRARY_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaLibraryMeasures.swift";
/** the assistant's, `assistant-`, */
export const SWIFT_ASSISTANT_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaAssistantMeasures.swift";
/** those of a touch, `touch-`, */
export const SWIFT_TOUCH_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaTouchMeasures.swift";
/** those of the map of the piece and what stands with it at the edges of the notes, `map-`, */
export const SWIFT_MAP_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaMapMeasures.swift";
/** the tempo's window, `tempo-`, */
export const SWIFT_TEMPO_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaTempoMeasures.swift";
/** those of the count before the music and the beats' dots, `count-`, */
export const SWIFT_COUNT_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaCountMeasures.swift";
/** those of a message, `message-`, */
export const SWIFT_MESSAGE_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaMessageMeasures.swift";
/** those of the bars over the screens and the windows, `bar-`, */
export const SWIFT_BAR_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaBarMeasures.swift";
export const SWIFT_MARGIN_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaMarginMeasures.swift";
export const SWIFT_BOOKMARK_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaBookmarkMeasures.swift";
/** and those of the shelf, `shelf-`. */
export const SWIFT_SHELF_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaShelfMeasures.swift";
/** and those of the reading help, `help-`. */
export const SWIFT_HELP_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaHelpMeasures.swift";
/** and those of the cards of «Инструменты», `tool-`. */
export const SWIFT_TOOL_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaToolMeasures.swift";
/** and those of recording oneself, `take-`. */
export const SWIFT_TAKE_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaTakeMeasures.swift";
/** and those of the list of the stack, `stack-`. */
export const SWIFT_STACK_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaStackMeasures.swift";
/** and those of two places compared, `compare-`. */
export const SWIFT_COMPARE_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaCompareMeasures.swift";
/** the windows' forms, `form-`, */
export const SWIFT_FORM_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaFormMeasures.swift";
/** the recording's screen, `record-`. */
export const SWIFT_RECORD_MEASURES = "src/ipad/App/MotiffLab/Platform/Polka/PolkaRecordMeasures.swift";
export const SWIFT_ICONS = "src/ipad/App/MotiffLab/Platform/Polka/PolkaIconName.swift";
export const CATALOGUE = "src/ipad/App/MotiffLab/PolkaIcons.xcassets";
export const CSS = "src/ipad/App/Web/polka-tokens.css";
/** The catalogue's folder that names the icons: `Image("Polka/play")`. */
export const NAMESPACE = "Polka";
/** The catalogue's folder that names the canvas's signs: `Image("PolkaCanvas/touch-swipe")`. */
export const SIGN_NAMESPACE = "PolkaCanvas";

const HEADER = "Generated by tools/polka/build.mjs from design/polka and tools/polka; do not edit.";

export function readJson(path) {
    return JSON.parse(readFileSync(`${root}${path}`, "utf8"));
}

/**
 * The tokens as the app builds with them: the kit's with the values of `holds` (token-holds.json) in place of theirs, a
 * value of parts keeping the parts a hold does not name; an icon's drawing is the value of `icons.<name>`. A hold of no token, or of the value the kit already has, is an error.
 */
export function heldTokens(tokens, holds) {
    const held = structuredClone(tokens);
    for (const [path, hold] of entries(holds)) {
        const token = path.split(".").reduce((group, key) => group?.[key], held);
        if (token?.$value === undefined) throw new Error(`${HOLDS}: no token ${path}`);
        const value = typeof hold.$value === "object" ? { ...token.$value, ...hold.$value } : hold.$value;
        if (JSON.stringify(value) === JSON.stringify(token.$value)) throw new Error(`${HOLDS}: ${path} is the kit's own value now, delete it`);
        token.$value = value;
        token.$description = [hold.$source, hold.$until && `until ${hold.$until}`].filter(Boolean).join("; ");
    }
    return held;
}

/** The kit's icons: name → the SVG's drawing (its children), without the file's metadata. */
export function readIcons(folder = `${root}${ICONS}`) {
    const icons = {};
    for (const file of readdirSync(folder).filter((name) => name.endsWith(".svg")).sort()) {
        const svg = readFileSync(`${folder}/${file}`, "utf8");
        const drawing = /^<svg[^>]*>([\s\S]*?)(?:<metadata>[\s\S]*<\/metadata>)?<\/svg>\s*$/.exec(svg.trim());
        if (!drawing) throw new Error(`${file}: not one <svg> element`);
        icons[file.slice(0, -4)] = drawing[1];
    }
    return icons;
}

/** The DTCG entries below `group` (keys without `$`), in the file's order: [name, entry]. */
function entries(group) {
    return Object.entries(group).filter(([key]) => !key.startsWith("$"));
}

/**
 * A token's value with its references followed: `{color.dark.text-2}` is the value of that token (DTCG aliases; the kit's
 * state colours name others so).
 */
export function resolve(tokens, value) {
    const alias = typeof value === "string" ? /^\{([\w.-]+)\}$/.exec(value) : null;
    if (!alias) return value;
    const target = alias[1].split(".").reduce((group, key) => group?.[key], tokens);
    if (target?.$value === undefined) throw new Error(`a reference to no token: ${value}`);
    return resolve(tokens, target.$value);
}

/** A group's colours with a value, references followed: [name, value]. */
function colourValues(tokens, group) {
    return entries(group ?? {}).filter(([, token]) => token.$value !== undefined).map(([name, token]) => [name, resolve(tokens, token.$value)]);
}

/** A token's name as a Swift identifier: `text-2` → `text2`, `on-ledge-muted` → `onLedgeMuted`, `2xs` → `xxs`. */
export function swiftName(name) {
    const spelled = name.replace(/^(\d)x/, (_, n) => "x".repeat(Number(n)));
    return spelled.replace(/-(\w)/g, (_, c) => c.toUpperCase());
}

function cssName(...parts) {
    return `--polka-${parts.join("-")}`;
}

/** `#RRGGBB` or `rgba(r,g,b,a)` → the Swift `PolkaRGBA(0xRRGGBB[, alpha: a])`. */
export function swiftColour(value) {
    const hex = /^#([0-9A-Fa-f]{6})$/.exec(value);
    if (hex) return `PolkaRGBA(0x${hex[1].toUpperCase()})`;
    const rgba = /^rgba\((\d+),\s*(\d+),\s*(\d+),\s*([\d.]+)\)$/.exec(value);
    if (!rgba) throw new Error(`not a colour the generator reads: ${value}`);
    const rgb = rgba.slice(1, 4).map((c) => Number(c).toString(16).padStart(2, "0").toUpperCase()).join("");
    return `PolkaRGBA(0x${rgb}, alpha: ${Number(rgba[4])})`;
}

/** `90mm` → `90`: a length of the glass itself, which is another number of points on each iPad; null for any other value. */
export function millimetres(value) {
    const match = /^([\d.]+)mm$/.exec(value);
    return match ? Number(match[1]) : null;
}

/** `44px` → `44`, `16.5px` → `16.5`. */
export function points(value) {
    const match = /^(-?[\d.]+)px$/.exec(value);
    if (!match) throw new Error(`not a dimension in px: ${value}`);
    return Number(match[1]);
}

function seconds(value) {
    const match = /^([\d.]+)(ms|s)$/.exec(value);
    if (!match) throw new Error(`not a duration in ms or s: ${value}`);
    return match[2] === "ms" ? Number(match[1]) / 1000 : Number(match[1]);
}

function doc(text, indent = "    ") {
    return text ? [`${indent}/// ${text}`] : [];
}

/** A colour pair: the light value and the dark one (nil where the kit gives none: the light one stands in, kit rules). */
function pair(light, dark) {
    return `PolkaColorPair(light: ${swiftColour(light)}, dark: ${dark === undefined ? "nil" : swiftColour(dark)})`;
}

/** The colours of a group with their dark pairs in `dark`: [name in tokens.json, Swift name, description, pair]. */
function pairs(tokens, group, dark, prefix = "") {
    const darkValues = Object.fromEntries(colourValues(tokens, dark));
    return colourValues(tokens, group).map(([name, value]) => [`${prefix}${name}`, swiftName(`${prefix}${name}`.replace(".", "-")),
        group[name].$description, pair(value, darkValues[name] ?? aliasDark(tokens, group[name], dark))]);
}

/** The dark value of the colour a token without one names (`color.shelf` is `{color.paper}`); undefined for none. */
function aliasDark(tokens, token, dark) {
    const alias = typeof token.$value === "string" ? /^\{([\w.-]+)\}$/.exec(token.$value) : null;
    if (!alias) return undefined;
    const path = alias[1].split(".");
    if (path[0] !== "color" || path[1] === "dark") return undefined;
    const target = path.slice(1).reduce((g, key) => g?.[key], dark);
    return target?.$value === undefined ? undefined : resolve(tokens, target.$value);
}

/** The palette's pairs: the colours (`color`) and their pressed and on states (`color.state`), with `color.dark`'s. */
function palettePairs(tokens) {
    const c = tokens.color;
    return [...pairs(tokens, c, c.dark), ...pairs(tokens, c.state, c.dark.state, "state.")];
}

/** The light colours with their dark pairs (`color.dark`), the light one again where the kit gives none (kit rules). */
function palette(tokens) {
    const colour = tokens.color;
    const all = palettePairs(tokens);
    const lines = all.flatMap(([, swift, description, value]) => [...doc(description), `    static let ${swift} = ${value}`]);
    for (const [name, value] of colourValues(tokens, colour.dark).filter(([name]) => !(name in colour))) {
        lines.push(...doc(colour.dark[name].$description), `    static let dark${swiftName(`-${name}`)} = ${swiftColour(value)}`);
    }
    lines.push("", "    /// Every pair above by its name in tokens.json, for the tests.",
        "    static let byName: [String: PolkaColorPair] = [", ...all.map(([name, swift]) => `        "${name}": ${swift},`), "    ]");
    return lines;
}

/** What is laid on the page (`color.pen`, `color.marker`, `color.fill`): one value in both themes, the page being white in both. */
function pageColours(tokens, group) {
    return colourValues(tokens, group).flatMap(([name, value]) => [...doc(group[name].$description), `    static let ${swiftName(name)} = ${swiftColour(value)}`]);
}

/** The `Color`s the views use, one per pair, each resolved by the theme the view is drawn in. */
function colours(tokens) {
    return palettePairs(tokens).map(([, swift]) => `    static let ${swift} = Color(polka: PolkaPalette.${swift})`);
}

/**
 * Sizes: a dimension in points; a width and a height (`{ width, height }`, or `WxH` for a screen) as a CGSize, any other
 * part of such a value (`handle`, `top`; all of an object without both, the slider's `track`, `thumb`, `height`) as a
 * dimension of its own, but a part that names another token (the cue's `border-color`), which is that token; a stroke style (`strokeStyle`) as its dash's lengths and its line cap.
 */
function dimensions(group) {
    return entries(group).flatMap(([name, token]) => {
        const value = token.$value;
        const id = swiftName(name);
        const size = typeof value === "string" ? /^(\d+)x(\d+)$/.exec(value) : null;
        let lines;
        if (token.$type === "duration") {
            // A time the kit's rules state and the tokens lack (the open strip's 3 s), in seconds as `motion`'s are.
            lines = [`    static let ${id}: TimeInterval = ${seconds(value)}`];
        } else if (token.$type === "number") {
            // A count the kit's rules state (the characters past which an own name takes two lines), or a share of a size.
            lines = [`    static let ${id}: ${Number.isInteger(value) ? "Int" : "CGFloat"} = ${value}`];
        } else if (token.$type === "color") {
            // A colour the kit's rules or the canvas give and the tokens lack (the left hand's lanes): the same in both themes,
            // or with the dark one the app takes beside it (`$dark`) until a kit has a token.
            const dark = token.$dark;
            lines = [`    static let ${id} = Color(polka: ${dark === undefined ? swiftColour(value) : pair(value, dark)})`];
        } else if (token.$type === "strokeStyle") {
            lines = [`    static let ${id}: [CGFloat] = [${value.dashArray.map(points).join(", ")}]`,
                `    static let ${id}Cap: CGLineCap = .${value.lineCap}`];
        } else if (typeof value === "object") {
            const sized = "width" in value && "height" in value;
            // A part that names another token (the cue's `border-color`, `mark-color`) is a colour, read by its own name.
            const parts = Object.entries(value).filter(([part, v]) => !(sized && (part === "width" || part === "height")) && !/^\{.*\}$/.test(v));
            lines = [...(sized ? [`    static let ${id} = CGSize(width: ${points(value.width)}, height: ${points(value.height)})`] : []),
                ...parts.map(([part, v]) => `    static let ${swiftName(`${name}-${part}`)}: CGFloat = ${points(v)}`)];
        } else if (millimetres(value) !== null) {
            lines = [`    static let ${id} = PolkaMillimetres(${millimetres(value)})`];
        } else if (size) {
            lines = [`    static let ${id} = CGSize(width: ${size[1]}, height: ${size[2]})`];
        } else {
            lines = [`    static let ${id}: CGFloat = ${points(value)}`];
        }
        return [...doc(token.$description ?? token.$source), ...lines];
    });
}

function families(font, faces) {
    return [
        ...entries(font.family).flatMap(([name, token]) => [
            ...doc(`${token.$value.join(", ")}${token.$description ? `: ${token.$description}` : ""}`),
            `    case ${swiftName(name)}`,
        ]),
        "",
        "    /// The faces the app carries (tools/polka/faces.json), by weight: their PostScript names.",
        "    static let faces: [PolkaFontFamily: [Int: String]] = [",
        ...entries(font.family).map(([name]) => {
            const own = faces.filter((face) => face.family === name).map((face) => `${face.weight}: "${face.postScript}"`);
            return `        .${swiftName(name)}: [${own.join(", ")}],`;
        }),
        "    ]",
    ];
}

/** The family `answer-head` names (22.12) is not in `font.family`: B-24 draws it in the titles' face, so it is that one. */
const FAMILY_NAMED = { serif: "title" };

/** The family of `font.family` a text style is set in. */
export function familyOf(token) {
    const named = /^\{font\.family\.(\w+)\}$/.exec(token.$value.fontFamily)[1];
    return FAMILY_NAMED[named] ?? named;
}

function textStyles(styles) {
    const names = styles.map(([name]) => name);
    const all = ["", "    /// Every style by its name in tokens.json, in the file's order: for the gallery and the tests.",
        "    static let all: [(name: String, style: PolkaTextStyle)] = [", ...names.map((n) => `        ("${n}", ${swiftName(n)}),`), "    ]"];
    return styles.flatMap(([name, token]) => {
        const v = token.$value;
        const tracking = v.letterSpacing ? Number(/^([\d.]+)em$/.exec(v.letterSpacing)[1]) : 0;
        return [...doc(token.$description), `    static let ${swiftName(name)} = PolkaTextStyle(family: .${swiftName(familyOf(token))}, weight: ${v.fontWeight}, `
            + `size: ${points(v.fontSize)}, lineHeight: ${v.lineHeight ?? 1}, trackingEm: ${tracking}, uppercase: ${v.textCase === "uppercase"})`];
    }).concat(all);
}

function shadows(group) {
    return entries(group).map(([name, token]) => {
        const v = token.$value;
        return `    static let ${swiftName(name)} = PolkaShadowToken(x: ${points(v.offsetX)}, y: ${points(v.offsetY)}, blur: ${points(v.blur)}, `
            + `spread: ${points(v.spread)}, colour: ${swiftColour(v.color)})`;
    });
}

/** Plain numbers (`opacity`): a fraction each. */
function numbers(group) {
    return entries(group).flatMap(([name, token]) => [...doc(token.$description), `    static let ${swiftName(name)}: Double = ${token.$value}`]);
}

/**
 * The behaviour numbers that count whole things (the beats of «−1» and «+1»), typed Int. DTCG has one `number` type,
 * so the kind is declared here by name, never read from how the value is written: a fraction written as 1 stays a
 * Double, and a count written as 5.5 fails the build.
 */
export const WHOLE_BEHAVIOURS = new Set(["tempo-fine-step", "count-in-bars-short", "count-in-bars-long", "tuning-hint"]);

/** A behaviour token's Swift type and value: a duration in seconds, a distance in points, a list of numbers, a declared count an Int, any other number a Double, a word a String (the shelf's step by the metronome's marks). */
export function behaviourType(name, token) {
    const v = token.$value;
    // The kit of 29.12 leaves some tokens without `$type`: a time is told by its unit.
    if (token.$type === "duration" || /^[\d.]+m?s$/.test(v)) return `TimeInterval = ${seconds(v)}`;
    if (Array.isArray(v)) return `[Double] = [${v.join(", ")}]`;
    if (token.$type === "dimension") return `CGFloat = ${points(v)}`;
    if (typeof v === "string") return `String = "${v}"`;
    if (!WHOLE_BEHAVIOURS.has(name)) return `Double = ${v}`;
    if (!Number.isInteger(v)) throw new Error(`behavior.${name} counts whole things, but is ${v}`);
    return `Int = ${v}`;
}

/** Behaviour (`behavior`): the hold's times, the speed's step, the thresholds (`behaviourType`). */
function behaviours(group) {
    return entries(group).flatMap(([name, token]) => [...doc(token.$description), `    static let ${swiftName(name)}: ${behaviourType(name, token)}`]);
}

/** The four numbers of a `cubic-bezier(…)`. */
function curve(easing) {
    const numbers = /^cubic-bezier\(([^)]*)\)$/.exec(easing)?.[1].split(",").map(Number) ?? [];
    if (numbers.length !== 4 || numbers.some(Number.isNaN)) throw new Error(`not a cubic-bezier: ${easing}`);
    return numbers;
}

/** The two control points of a curve, as Swift writes them. */
function curvePoints(easing) {
    const [x1, y1, x2, y2] = curve(easing);
    return `CGPoint(x: ${x1}, y: ${y1}), CGPoint(x: ${x2}, y: ${y2})`;
}

/** Durations, and beside one the motion it is, where the kit gives its curve (`easing`): the same time along that curve, for SwiftUI and as the curve's points for UIKit. */
function durations(group) {
    return entries(group).flatMap(([name, token]) => [
        ...doc(token.$description), `    static let ${swiftName(name)}: TimeInterval = ${seconds(token.$value)}`,
        ...(token.easing ? [`    /// \`${swiftName(name)}\` along the kit's curve.`,
            `    static let ${swiftName(name)}Move = Animation.timingCurve(${curve(token.easing).join(", ")}, duration: ${seconds(token.$value)})`,
            `    static let ${swiftName(name)}Curve = (${curvePoints(token.easing)})`] : []),
    ]);
}

function swiftEnum(name, summary, lines, kind = "enum") {
    return ["", `/// ${summary}`, `${kind} ${name} {`, ...lines, "}"];
}

/** A Swift file of typed tokens: the header, what the file holds (`about`) and its enums. */
function swiftTokenFile(about, enums) {
    return [
        `// ${HEADER}`,
        `// The values of the kit «Полка» by name (design/polka/tokens.json): ${about}. What they mean is in`,
        "// design/polka/kit-rules.ru.md. The types they are made of and the views that use them are written by hand beside it.",
        "import SwiftUI",
        ...enums.flat(),
        "",
    ].join("\n");
}

/** The Swift file of the colour tokens. */
export function swiftTokens(tokens) {
    const c = tokens.color;
    return swiftTokenFile("the colours (the text styles are in PolkaTypeTokens.swift, the sizes in PolkaSizeTokens.swift, the kit's measures in PolkaMeasures.swift)", [
        swiftEnum("PolkaPalette", "The colours (`color`, `color.state`): each light value with its dark one (`color.dark`); nil where none.",
            palette(tokens)),
        swiftEnum("PolkaColor", "The colours as SwiftUI resolves them in the theme a view is drawn in.", colours(tokens)),
        swiftEnum("PolkaPen", "The pen's colours (`color.pen`), the musician's to choose from: the same in both themes, as the page is.",
            pageColours(tokens, c.pen)),
        swiftEnum("PolkaMarker", "The marker's colours (`color.marker`), the same in both themes.", pageColours(tokens, c.marker)),
        swiftEnum("PolkaFill", "The colours that fill bars (`color.fill`), the same in both themes.", pageColours(tokens, c.fill)),
    ]).replace(/ = PolkaColorPair\(light: (.*), dark: nil\)/g, " = PolkaColorPair(light: $1)");
}

/** The Swift file of the families and the text styles. */
export function swiftTypeTokens(tokens, faces) {
    return swiftTokenFile("the families and the text styles (the colours are in PolkaTokens.swift)", [
        swiftEnum("PolkaFontFamily", "The four families (`font.family`), each with its role.", families(tokens.font, faces)),
        swiftEnum("PolkaType", "The text styles (`typography`).", textStyles(entries(tokens.typography))),
    ]);
}

/** The Swift file of the spacing, radii, sizes, shadows, durations, opacities and behaviour. */
export function swiftSizeTokens(tokens) {
    return swiftTokenFile("spacing, radii, sizes, shadows, durations, opacities and behaviour (the colours are in PolkaTokens.swift)", [
        swiftEnum("PolkaSpace", "Spacing (`space`), in points.", dimensions(tokens.space)),
        swiftEnum("PolkaRadius", "Corner radii (`radius`), in points.", dimensions(tokens.radius)),
        swiftEnum("PolkaSize", "Sizes of the screen's areas and controls (`size`), in points.", dimensions(tokens.size)),
        swiftEnum("PolkaShadow", "The shadows (`shadow`).", shadows(tokens.shadow)),
        swiftEnum("PolkaMotion", "Durations (`motion`), in seconds.", durations(tokens.motion)),
        swiftEnum("PolkaOpacity", "Opacities (`opacity`), from 0 to 1.", numbers(tokens.opacity)),
        swiftEnum("PolkaBehavior", "Behaviour (`behavior`): thresholds as fractions or points, steps as whole numbers, times in seconds.",
            behaviours(tokens.behavior)),
    ]);
}

/** A Swift file of the kit's measures (kit-measures.json): the enum `name` of those `about` tells of. */
function swiftMeasureFile(name, about, measures) {
    return [
        `// ${HEADER}`,
        `// What the kit «Полка» gives ${about} in its rules or on the canvas, not in tokens.json`,
        "// (tools/polka/kit-measures.json): each moves to PolkaSizeTokens.swift when a kit has a token for it.",
        "import SwiftUI",
        ...swiftEnum(name, `What the kit's rules or the canvas give ${about} in words, not in tokens.json (tools/polka/kit-measures.json).`, dimensions(measures)),
        "",
    ].join("\n");
}

/** The Swift files of the kit's measures: a PDF's screens' (`pdf-…`), the stylus' (`stylus-…`), the falling notes'
 * (`lane-…`), the account's windows' (`signin-…`), the library's (`library-…`), the assistant's (`assistant-…`),
 * a touch's (`touch-…`), the bars' (`bar-…`), the bookmarks' (`bookmark-…`), a margin note's (`margin-…`), the piece's map's (`map-…`), the tempo's window's (`tempo-…`), the count's (`count-…`),
 * the shelf's (`shelf-…`), a message's (`message-…`), the reading help's (`help-…`), the windows' forms' (`form-…`), the recording's screen's (`record-…`), the tools' cards' (`tool-…`), recording oneself's (`take-…`), the stack's list's (`stack-…`) and two places' compared (`compare-…`), named without it, and the rest; a led label's (`carry-…`), «Разделить здесь»'s (`divide-…`), the draft's sheet's (`draft-…`) and the plate's of a try in the notes (`try-…`) are the page's alone. */
export function swiftMeasures(measures) {
    const all = Object.entries(measures);
    const those = (prefix) => Object.fromEntries(all.filter(([name]) => name.startsWith(prefix)).map(([name, measure]) => [name.slice(prefix.length), measure]));
    const rest = Object.fromEntries(all.filter(([name]) => !/^(pdf|stylus|lane|signin|library|assistant|touch|bar|bookmark|margin|map|tempo|count|shelf|message|help|form|tool|take|draft|try|stack|compare|record|carry|divide)-/.test(name)));
    return {
        [SWIFT_MEASURES]: swiftMeasureFile("PolkaMeasure", "for all the screens", rest),
        [SWIFT_PDF_MEASURES]: swiftMeasureFile("PolkaPdfMeasure", "for a PDF's screens", those("pdf-")),
        [SWIFT_STYLUS_MEASURES]: swiftMeasureFile("PolkaStylusMeasure", "for the stylus", those("stylus-")),
        [SWIFT_LANE_MEASURES]: swiftMeasureFile("PolkaLaneMeasure", "for the falling notes", those("lane-")),
        [SWIFT_SIGNIN_MEASURES]: swiftMeasureFile("PolkaSigninMeasure", "for the account's windows", those("signin-")),
        [SWIFT_LIBRARY_MEASURES]: swiftMeasureFile("PolkaLibraryMeasure", "for the library", those("library-")),
        [SWIFT_ASSISTANT_MEASURES]: swiftMeasureFile("PolkaAssistantMeasure", "for the assistant", those("assistant-")),
        [SWIFT_TOUCH_MEASURES]: swiftMeasureFile("PolkaTouchMeasure", "for a touch and the dialog of what touches do", those("touch-")),
        [SWIFT_MAP_MEASURES]: swiftMeasureFile("PolkaMapMeasure", "for the map of the piece", those("map-")),
        [SWIFT_TEMPO_MEASURES]: swiftMeasureFile("PolkaTempoMeasure", "for the tempo's window", those("tempo-")),
        [SWIFT_COUNT_MEASURES]: swiftMeasureFile("PolkaCountMeasure", "for the count before the music and the beats' dots", those("count-")),
        [SWIFT_BAR_MEASURES]: swiftMeasureFile("PolkaBarMeasure", "for the bars over the screens and the windows", those("bar-")),
        [SWIFT_MESSAGE_MEASURES]: swiftMeasureFile("PolkaMessageMeasure", "for a message after an action", those("message-")),
        [SWIFT_MARGIN_MEASURES]: swiftMeasureFile("PolkaMarginMeasure", "for a margin note's sign and panel", those("margin-")),
        [SWIFT_BOOKMARK_MEASURES]: swiftMeasureFile("PolkaBookmarkMeasure", "for the bookmarks' button and list", those("bookmark-")),
        [SWIFT_SHELF_MEASURES]: swiftMeasureFile("PolkaShelfMeasure", "for the piece screens' shelf", those("shelf-")),
        [SWIFT_HELP_MEASURES]: swiftMeasureFile("PolkaHelpMeasure", "for «Помощь в чтении»", those("help-")),
        [SWIFT_FORM_MEASURES]: swiftMeasureFile("PolkaFormMeasure", "for the windows' forms", those("form-")),
        [SWIFT_RECORD_MEASURES]: swiftMeasureFile("PolkaRecordMeasure", "for the screen of a recording", those("record-")),
        [SWIFT_TOOL_MEASURES]: swiftMeasureFile("PolkaToolMeasure", "for the cards of «Инструменты»", those("tool-")),
        [SWIFT_TAKE_MEASURES]: swiftMeasureFile("PolkaTakeMeasure", "for recording oneself", those("take-")),
        [SWIFT_STACK_MEASURES]: swiftMeasureFile("PolkaStackMeasure", "for the list of the stack", those("stack-")),
        [SWIFT_COMPARE_MEASURES]: swiftMeasureFile("PolkaCompareMeasure", "for two places one under the other", those("compare-")),
    };
}

/** The canvas's signs the icons lack (canvas-signs.json): name → { viewBox, strokeWidth, drawing }. */
export function readSigns() {
    return Object.fromEntries(entries(readJson(SIGNS)));
}

/** The Swift enums of the icons' names, each the file name of its SVG, and of the canvas's signs' names. */
export function swiftIconNames(icons, signs) {
    const names = Object.keys(icons);
    return [
        `// ${HEADER}`,
        "",
        `/// The kit's ${names.length} icons by name (design/polka/icons, 24 grid, stroke 1.75): an image of PolkaIcons.xcassets each.`,
        "enum PolkaIconName: String, CaseIterable, Sendable {",
        ...names.map((name) => `    case ${swiftName(name)}${swiftName(name) === name ? "" : ` = "${name}"`}`),
        "}",
        "",
        "extension PolkaIconName {",
        "    /// The icon's image in the asset catalogue.",
        `    var assetName: String { "${NAMESPACE}/" + rawValue }`,
        "    /// It keeps its two colours, never tinted (kit rules, «Знаки стопки»).",
        `    var coloured: Bool { ${Object.keys(COLOURED_ICONS).map((name) => `self == .${swiftName(name)}`).join(" || ")} }`,
        "}",
        "",
        `/// The ${Object.keys(signs).length} signs the canvas draws that the kit's icons lack (tools/polka/canvas-signs.json, each with its source): an image of`,
        `/// PolkaIcons.xcassets each, under ${SIGN_NAMESPACE}/.`,
        "enum PolkaSignName: String, CaseIterable, Sendable {",
        ...Object.keys(signs).map((name) => `    case ${swiftName(name)}${swiftName(name) === name ? "" : ` = "${name}"`}`),
        "}",
        "",
        "extension PolkaSignName {",
        "    /// The sign's image in the asset catalogue.",
        `    var assetName: String { "${SIGN_NAMESPACE}/" + rawValue }`,
        "}",
        "",
    ].join("\n");
}

/**
 * One icon or sign as a file of its own for the catalogue: black, which the app tints as a template, at its own stroke
 * and grid (the icons': 24, stroke 1.75); in its own colours, `ink` in the place of the text's.
 */
export function standalone(drawing, viewBox = "0 0 24 24", strokeWidth = "1.75", ink = "#000000") {
    const inked = drawing.replaceAll("currentColor", ink);
    const [, , width, height] = viewBox.split(" ");
    return `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="${viewBox}" fill="none" stroke="${ink}" `
        + `stroke-width="${strokeWidth}" stroke-linecap="round" stroke-linejoin="round">${inked}</svg>\n`;
}

function json(value) {
    return `${JSON.stringify(value, null, 2)}\n`;
}

/** The icons of two colours (kit rules, «Знаки стопки»), which the app never tints: the token of the colour that stands in the text's place. */
export const COLOURED_ICONS = { "stopka-dobavit": "stack-out", "stopka-lezhit": "stack-in" };

/** The asset catalogue's files: path inside the catalogue → content; the icons under NAMESPACE, the signs under SIGN_NAMESPACE. */
export function catalogue(icons, signs = {}, colours = {}) {
    const info = { author: "xcode", version: 1 };
    const files = { "Contents.json": json({ info }) };
    const images = [
        [NAMESPACE, Object.entries(icons).map(([name, drawing]) => [name, standalone(drawing, undefined, undefined, colours[COLOURED_ICONS[name]]?.$value)])],
        [SIGN_NAMESPACE, Object.entries(signs).map(([name, sign]) => [name, standalone(sign.drawing, sign.viewBox, sign.strokeWidth)])],
    ];
    for (const [namespace, svgs] of images) {
        files[`${namespace}/Contents.json`] = json({ info, properties: { "provides-namespace": true } });
        for (const [name, svg] of svgs) {
            files[`${namespace}/${name}.imageset/${name}.svg`] = svg;
            files[`${namespace}/${name}.imageset/Contents.json`] = json({
                images: [{ filename: `${name}.svg`, idiom: "universal" }],
                info,
                properties: { "preserves-vector-representation": true, "template-rendering-intent": name in COLOURED_ICONS ? "original" : "template" },
            });
        }
    }
    return files;
}

/** A group's colours as CSS, `#RRGGBB` or `rgba()` as the kit writes them, references followed. */
function cssColours(tokens, colour, prefix = []) {
    return colourValues(tokens, colour).map(([name, value]) => `  ${cssName("color", ...prefix, name)}: ${value};`);
}

/** Sizes as CSS: a dimension; a width and a height as two (`-width`, `-height`), with any other part; a stroke style as its dash and its cap. */
function cssSizes(group) {
    return entries(group).flatMap(([name, t]) => {
        const v = t.$value;
        if (t.$type === "strokeStyle") return [`  ${cssName("size", name)}: ${v.dashArray.join(" ")};`, `  ${cssName("size", name, "cap")}: ${v.lineCap};`];
        if (typeof v === "object") return Object.entries(v).map(([part, value]) => `  ${cssName("size", name, part)}: ${cssReference(value)};`);
        return v.endsWith("px") ? [`  ${cssName("size", name)}: ${v};`] : [];
    });
}

/** A part that names another token (`{color.playhead}`) as that token's variable, which follows the theme; any other as written. */
function cssReference(value) {
    const alias = /^\{([\w.-]+)\}$/.exec(value);
    return alias ? `var(${cssName(...alias[1].split("."))})` : value;
}

/** The dark values of the colours that have none of their own and name one that has (`color.shelf` is `{color.paper}`). */
function cssAliasDark(tokens) {
    const c = tokens.color;
    return entries(c).filter(([name, token]) => token.$value !== undefined && c.dark[name]?.$value === undefined)
        .map(([name, token]) => [name, aliasDark(tokens, token, c.dark)]).filter(([, value]) => value !== undefined)
        .map(([name, value]) => `  ${cssName("color", name)}: ${value};`);
}

/** The kit's icons the notes page draws itself (a label's sign over the notes): each a mask image by name, `--polka-icon-mtag`. */
export const PAGE_ICONS = ["mtag", "hand", "play", "pause", "left", "right", "down", "more", "insert", "undo", "ask", "note", "wave"];

/** The canvas's signs that page draws too, as its icons: a bookmark's flag, `--polka-icon-bookmark-on`, and the sign of «Разделить здесь». */
const PAGE_SIGNS = ["bookmark-on", "split"];

/** An icon as the page's mask image: the catalogue's own file of it (`standalone`, given `form`), as a data URL. */
function cssIcon(name, drawing, ...form) {
    return `  ${cssName("icon", name)}: url("data:image/svg+xml,${encodeURIComponent(standalone(drawing, ...form).trim())}");`;
}

/**
 * The web pages' tokens: the light theme on :root, the dark one when the app sets data-polka-theme="dark"; and the notes
 * page's own icons of the kit (`icons`, name → drawing; PAGE_ICONS of them) and signs of the canvas (`signs`; PAGE_SIGNS).
 */
export function css(tokens, measures, faces, icons = {}, signs = {}) {
    const c = tokens.color;
    const quote = (family) => (/[\s]/.test(family) && !family.includes("-apple") ? `"${family}"` : family);
    const lines = [
        `/* ${HEADER} */`,
        "/* The kit «Полка»'s values for the app's web pages (WKWebView): the light theme on :root; the dark one where the app",
        "   sets data-polka-theme=\"dark\" on <html>, which only the falling notes' page has: the notes stay on a white page.",
        "   The faces are the app's own (the page runs in another process, which the app's registered fonts do not reach). */",
        ...faces.map((face) => `@font-face { font-family: "${tokens.font.family[face.family].$value[0]}"; font-weight: ${face.weight}; `
            + `src: url("../${FONTS.split("/").pop()}/${face.file}"); }`),
        "",
        ":root {",
        ...cssColours(tokens, c),
        ...["state", "pen", "marker", "fill"].flatMap((group) => cssColours(tokens, c[group], [group])),
        ...entries(tokens.font.family).map(([name, t]) => `  ${cssName("font", name)}: ${t.$value.map(quote).join(", ")};`),
        ...entries(tokens.typography).map(([name, t]) =>
            `  ${cssName("type", name)}: ${t.$value.fontWeight} ${t.$value.fontSize}/${t.$value.lineHeight ?? 1} var(${cssName("font", familyOf(t))});`),
        ...["space", "radius"].flatMap((group) => entries(tokens[group]).map(([name, t]) => `  ${cssName(group, name)}: ${t.$value};`)),
        ...cssSizes(tokens.size),
        ...entries(measures).map(([name, t]) => `  ${cssName("measure", name)}: ${t.$value};`),
        ...entries(tokens.shadow).map(([name, t]) => {
            const v = t.$value;
            return `  ${cssName("shadow", name)}: ${v.offsetX} ${v.offsetY} ${v.blur} ${v.spread} ${v.color};`;
        }),
        ...entries(tokens.motion).flatMap(([name, t]) => [`  ${cssName("motion", name)}: ${t.$value};`, ...(t.easing ? [`  ${cssName("motion", name)}-easing: cubic-bezier(${curve(t.easing).join(", ")});`] : [])]),
        // The behaviour a page itself keeps: the distances (`touch-slop`), the hold that takes a label and the seconds «Авто» of the falling notes shows ahead; the other times and the steps are the app's.
        ...entries(tokens.behavior).filter(([name, t]) => t.$type === "dimension" || name === "label-hold" || name.startsWith("fall-")).map(([name, t]) => `  ${cssName("behavior", name)}: ${t.$value};`),
        ...entries(tokens.opacity).map(([name, t]) => `  ${cssName("opacity", name)}: ${t.$value};`),
        ...PAGE_ICONS.filter((name) => icons[name] !== undefined).map((name) => cssIcon(name, icons[name])),
        ...PAGE_SIGNS.filter((name) => signs[name] !== undefined).map((name) => cssIcon(name, signs[name].drawing, signs[name].viewBox, signs[name].strokeWidth)),
        "}",
        "",
        ':root[data-polka-theme="dark"] {',
        ...cssColours(tokens, c.dark),
        ...cssAliasDark(tokens),
        ...cssColours(tokens, c.dark.state, ["state"]),
        "}",
        "",
    ];
    return lines.join("\n");
}

/** Every file this writes: path from the repository's root → content; the catalogue's under CATALOGUE. */
export function outputs() {
    const drawings = Object.fromEntries(Object.entries(readIcons()).map(([name, drawing]) => [name, { $value: drawing }]));
    const tokens = heldTokens({ ...readJson(TOKENS), icons: drawings }, readJson(HOLDS));
    const measures = readJson(MEASURES);
    const faces = readJson(FACES).faces;
    const icons = Object.fromEntries(entries(tokens.icons).map(([name, icon]) => [name, icon.$value]));
    const signs = readSigns();
    const files = {
        [SWIFT_TOKENS]: swiftTokens(tokens),
        [SWIFT_TYPE_TOKENS]: swiftTypeTokens(tokens, faces),
        [SWIFT_SIZE_TOKENS]: swiftSizeTokens(tokens),
        ...swiftMeasures(measures),
        [SWIFT_ICONS]: swiftIconNames(icons, signs),
        [CSS]: css(tokens, measures, faces, icons, signs),
    };
    for (const [path, content] of Object.entries(catalogue(icons, signs, tokens.color))) files[`${CATALOGUE}/${path}`] = content;
    return files;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
    rmSync(`${root}${CATALOGUE}`, { recursive: true, force: true });
    const files = outputs();
    for (const [path, content] of Object.entries(files)) {
        mkdirSync(dirname(`${root}${path}`), { recursive: true });
        writeFileSync(`${root}${path}`, content);
    }
    console.log(`${Object.keys(files).length} files written: ${SWIFT_TOKEN_FILES.join(", ")}, ${SWIFT_MEASURES}, ${SWIFT_PDF_MEASURES}, ${SWIFT_STYLUS_MEASURES}, ${SWIFT_LANE_MEASURES}, ${SWIFT_ICONS}, ${CSS}, ${CATALOGUE}`);
}
