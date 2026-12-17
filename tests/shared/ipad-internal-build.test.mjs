// «Добавить по ссылке» is only in the test build (2.0 stage 2, brief 4.1.13, canvas B-151): a build for the App Store
// has no trace of it, no text and no code path. The test build is made with MOTIFF_INTERNAL=YES, which adds
// project.internal.yml: the folder src/ipad/Internal, YouTubeKit and the compile condition INTERNAL_TOOLS. Here the
// default build is read as the compiler reads it, with every `#if INTERNAL_TOOLS` part taken out: nothing left names
// the download, its dialog, its words or its library, and the words the app carries do not hold its texts.
//   node --test tests/shared

import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { test } from "node:test";

const ipad = new URL("../../src/ipad/", import.meta.url);
const app = new URL("App/MotiffLab/", ipad);
const read = (url) => readFileSync(url, "utf8");
const filesOf = (folder, pattern) => readdirSync(folder, { recursive: true }).filter((file) => pattern.test(file)).sort();

/** What names the test build's way in: the download, its dialog and row, the intake's calls for it, its library. */
const TRACE = /youtu|SoundCloud|PolkaLink|askLink|YouTubeKit|\bdownloading\(|\bbyLink\b/i;
/** The texts of the way in, in either language. */
const WORDS = /youtube|soundcloud|добавить по ссылке|add by a link|тестовая сборка|test build/i;

/**
 * A line without its `//` comment, which no build carries. A `//` inside a string («"https://youtube.com/…"») or
 * inside a multi-line string (`inText`: the line starts in one) is code; answers the code and whether the next line
 * starts in a multi-line string.
 */
function withoutComment(line, inText) {
    let multi = inText;
    let single = false;
    for (let at = 0; at < line.length; at++) {
        if (line.startsWith('"""', at)) {
            if (!single) multi = !multi;
            at += 2;
        } else if (line[at] === "\\" && (single || multi)) {
            at++;
        } else if (line[at] === '"' && !multi) {
            single = !single;
        } else if (!single && !multi && line.startsWith("//", at)) {
            return { code: line.slice(0, at), inText: multi };
        }
    }
    return { code: line, inText: multi };
}

/**
 * Swift as the default build compiles it: the lines between `#if INTERNAL_TOOLS` and its `#else` or `#endif` are
 * left out (conditions inside are followed), and so are comments (`withoutComment`).
 */
function shipped(source) {
    const kept = [];
    /** One entry per open `#if`: whether it is the internal one, and whether its lines are compiled now. */
    const open = [];
    let inText = false;
    for (const line of source.split("\n")) {
        const directive = /^\s*#(if|elseif|else|endif)\b(.*)$/.exec(line);
        if (directive?.[1] === "if") {
            const internal = /^\s*INTERNAL_TOOLS\s*$/.test(directive[2]);
            assert.ok(internal || !directive[2].includes("INTERNAL_TOOLS"), `a condition this check cannot read: ${line.trim()}`);
            open.push({ internal, compiled: !internal });
        } else if (directive?.[1] === "elseif") {
            assert.ok(!open.at(-1).internal && !directive[2].includes("INTERNAL_TOOLS"), `a condition this check cannot read: ${line.trim()}`);
        } else if (directive?.[1] === "else") {
            if (open.at(-1).internal) open.at(-1).compiled = true;
        } else if (directive?.[1] === "endif") {
            open.pop();
        } else if (open.every((block) => block.compiled)) {
            const read = withoutComment(line, inText);
            inText = read.inText;
            kept.push(read.code);
        }
    }
    assert.equal(open.length, 0, "every #if is closed");
    return kept.join("\n");
}

test("the default build's Swift names nothing of «Добавить по ссылке»", () => {
    const swift = filesOf(app, /\.swift$/);
    assert.ok(swift.length > 300, `only ${swift.length} Swift files found`);
    const traces = [];
    let internal = 0;
    for (const file of swift) {
        const source = read(new URL(file, app));
        if (source.includes("INTERNAL_TOOLS")) internal++;
        shipped(source).split("\n").forEach((line) => {
            if (TRACE.test(line)) traces.push(`${file}: ${line.trim()}`);
        });
    }
    assert.deepEqual(traces, [], "keep these inside #if INTERNAL_TOOLS, or in src/ipad/Internal");
    // The check reads something: the app does have its internal parts, and the pattern finds them there.
    assert.ok(internal >= 2, "the app's #if INTERNAL_TOOLS parts were found");
    const intake = read(new URL("Workspace/PolkaIntake/PolkaIntake.swift", app));
    assert.match(intake, TRACE);
    assert.doesNotMatch(shipped(intake), TRACE);
});

test("the reading of #if INTERNAL_TOOLS keeps the other part and what lies outside", () => {
    const source = ["a", "#if INTERNAL_TOOLS", "askLink()", "#if DEBUG", "x", "#endif", "#else", "b", "#endif", "#if DEBUG", "c // askLink", "#endif"].join("\n");
    assert.equal(shipped(source), "a\nb\nc ");
    assert.throws(() => shipped("#if DEBUG || INTERNAL_TOOLS\n#endif"), /cannot read/);
    // A link in a string is code, not a comment, and so is one in a multi-line string; a comment after it goes.
    assert.match(shipped('let link = "https://youtube.com/watch" // a note'), TRACE);
    assert.equal(shipped('let link = "https://a.b/c" // a note'), 'let link = "https://a.b/c" ');
    assert.equal(shipped('let quote = "\\"//" // a note'), 'let quote = "\\"//" ');
    assert.match(shipped('let text = """\nsee https://youtu.be/x\n"""'), TRACE);
});

test("the words the app carries hold none of its texts", () => {
    const shared = new URL("../../src/shared/wwwroot/i18n/", import.meta.url);
    const files = [
        ...filesOf(app, /\.(?:en|ru)\.json$/).map((file) => new URL(file, app)),
        ...filesOf(shared, /\.json$/).map((file) => new URL(file, shared)),
    ];
    assert.ok(files.length > 10, `only ${files.length} files of words found`);
    const found = [];
    for (const file of files) {
        for (const [key, text] of Object.entries(JSON.parse(read(file)))) {
            if (WORDS.test(key) || WORDS.test(String(text))) found.push(`${file.pathname.split("/src/")[1]}: ${key}`);
        }
    }
    assert.deepEqual(found, [], "the test build's words are written in src/ipad/Internal, never in the app's files of words");
    // They are where the test build compiles them.
    assert.match(read(new URL("Internal/PolkaLinkDialog.swift", ipad)), WORDS);
});

test("the project carries the test build's folder and library only with MOTIFF_INTERNAL", () => {
    const project = read(new URL("App/project.yml", ipad)).replace(/#.*$/gm, "");
    assert.doesNotMatch(project, /YouTubeKit|\.\.\/Internal|tests\/ipad\/Internal|INTERNAL_TOOLS/, "project.yml itself names none of it");
    assert.match(project, /-\s*path:\s*project\.internal\.yml\s*\n\s*enable:\s*\$\{MOTIFF_INTERNAL\}/, "the internal part is switched by MOTIFF_INTERNAL alone");
    const internal = read(new URL("App/project.internal.yml", ipad));
    assert.match(internal, /path:\s*\.\.\/Internal/);
    assert.match(internal, /SWIFT_ACTIVE_COMPILATION_CONDITIONS:.*INTERNAL_TOOLS/);
    assert.doesNotMatch(read(new URL("App/Config/Info.plist", ipad)), TRACE);
    // Nothing of the app's own folders is compiled only there: the dialog and the download live outside the app's Swift.
    const outside = readdirSync(new URL("Internal/", ipad)).sort();
    assert.deepEqual(outside, ["PolkaLinkDialog.swift", "YouTubeAudio.swift"]);
});
