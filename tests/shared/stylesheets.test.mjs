// The iPad's pages' stylesheets close every brace they open. One rule left open in the web app's app.css (2026-11-01)
// made browsers with CSS nesting read the rest as nested inside it.
//   node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const root = new URL("../../", import.meta.url);
const sheets = ["src/ipad/App/Web/polka-tokens.css", "src/ipad/App/Web/score.css", "src/ipad/App/Web/roll.css"];

for (const sheet of sheets) {
    test(`${sheet} closes every brace it opens`, () => {
        const text = readFileSync(new URL(sheet, root), "utf8")
            .replace(/\/\*[\s\S]*?\*\//g, "")
            .replace(/"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'/g, '""');
        let depth = 0;
        let line = 1;
        const open = [];
        for (const ch of text) {
            if (ch === "\n") line++;
            else if (ch === "{") { depth++; open.push(line); }
            else if (ch === "}") { depth--; open.pop(); assert.ok(depth >= 0, `an extra } on line ${line} (comments removed)`); }
        }
        assert.equal(depth, 0, `a { left open, opened on line ${open.at(-1)} (comments removed)`);
    });
}

// Kit «Полка», «Тёмная тема»: «нотные знаки рисуются цветом ink». Verovio's picture names black on its inner svg and
// fills by the default, so without this rule the dark page showed black notes (test build 1.20, the screens compared).
test("score.css draws the engraved signs in ink", () => {
    const text = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    const rule = /\.page svg\.definition-scale\s*\{([^}]*)\}/.exec(text)?.[1] ?? "";
    assert.match(rule, /(^|;)\s*color:\s*var\(--polka-color-ink\)/);
    assert.match(rule, /(^|;)\s*fill:\s*var\(--polka-color-ink\)/);
});
