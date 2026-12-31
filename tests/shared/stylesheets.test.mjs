// The iPad's pages' stylesheets close every brace they open. One rule left open in the web app's app.css (2026-11-01)
// made browsers with CSS nesting read the rest as nested inside it.
//   node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const root = new URL("../../", import.meta.url);
const sheets = ["src/ipad/App/Web/polka-tokens.css", "src/ipad/App/Web/score.css", "src/ipad/App/Web/roll.css", "src/ipad/App/Web/draft.css",
    "src/ipad/App/Web/compare.css"];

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

// Kit «Полка», «Белая страница и тёплая бумага» (24.12, #1284): the page of notes is white in the dark theme too, and all
// that lies on it takes the light values; only the falling notes' page follows the theme.
test("the notes' pages know of no theme, and their ground is the page's white", () => {
    for (const path of ["src/ipad/App/Web/score.css", "src/ipad/App/Web/excerpt.css", "src/ipad/App/Web/compare.css", "src/ipad/App/Web/compare.js", "src/ipad/App/Web/score.js", "src/ipad/App/Web/pictures.js",
        "src/shared/Scripts/score/ipad-page/page-layout.ts"]) {
        assert.doesNotMatch(readFileSync(new URL(path, root), "utf8"), /data-polka-theme/, path);
    }
    const text = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    for (const ground of ["body", ".page", "#ahead"]) {
        const rule = new RegExp(`(?:^|\\n)${ground.replace(".", "\\.")} \\{([^}]*)\\}`).exec(text)?.[1] ?? "";
        assert.match(rule, /background: var\(--polka-color-page\)/, ground);
    }
});

// Kit «Полка», «Тёмная тема»: «нотные знаки рисуются светлым значением ink». Verovio's picture names black on its inner svg
// and fills by the default, so without this rule the signs were black, not the kit's ink.
test("score.css draws the engraved signs in ink", () => {
    const text = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    const rule = /\.page svg\.definition-scale\s*\{([^}]*)\}/.exec(text)?.[1] ?? "";
    assert.match(rule, /(^|;)\s*color:\s*var\(--polka-color-ink\)/);
    assert.match(rule, /(^|;)\s*fill:\s*var\(--polka-color-ink\)/);
});

// Kit «Полка»: a mark over the notes never tints them. The place's band and the lead bar's stripes, laid over the notes at
// `band`'s 24 %, turned a head under them from #141414 to #463B25 (S10 of the 1.22 screen check);
// multiplied, they leave the ink as it is and the white paper the kit's band.
test("score.css multiplies the place's band with the page, so the heads under it stay ink", () => {
    const text = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    const rule = /(?:^|\n):is\(([^)]*)\)\s*\{([^}]*mix-blend-mode[^}]*)\}/.exec(text);
    assert.ok(rule, "a rule for the marks");
    assert.deepEqual(rule[1].split(",").map((name) => name.trim()).sort(), [".asked-band", ".gone-to", ".lead-bar", ".sel-band"]);
    assert.match(rule[2], /(^|;)\s*mix-blend-mode:\s*multiply/);
});
