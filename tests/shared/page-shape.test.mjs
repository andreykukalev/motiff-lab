// The shape of the score's pages on the iPad («Ноты крупнее», v1.7 e-6; Scripts/score/page-shape.ts): read from the pages
// Verovio laid out at 170 % for an 11-inch iPad's landscape room, set on the document by `show({ screen })`, taken by the
// Contents' pictures, and used by Web/score.css for every page's size and the one column of «Лентой».
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { A4_SHAPE, markPageShape, pageShape, pictureHeight } from "../../src/shared/wwwroot/js/score/page-shape.js";
import { readPage } from "../../src/shared/wwwroot/js/score/page-reader.js";
import { A4_LAYOUT } from "../../src/shared/wwwroot/js/score/score-page.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const root = new URL("../../", import.meta.url);
/** As Engraver.larger(percent: 170, on: 1162 × 646, two A4 pages as high) gives it (LargerNotesTests.swift). */
const LARGER_170 = { ...A4_LAYOUT, pageWidth: 3142, pageHeight: 1747 };

/** The pages Verovio lays Für Elise out on with `options`, as the page reads them. */
async function pagesOf(options) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions(options);
    assert.ok(toolkit.loadData(readFileSync(new URL("tests/contracts/elise.musicxml", root), "utf8")));
    return Array.from({ length: toolkit.getPageCount() }, (_, index) => readPage(toolkit.renderToSVG(index + 1), index + 1));
}

test("the pages laid out for the screen have the room's shape, A4's have A4's, and none read yet A4's", async () => {
    const [width, height] = pageShape(await pagesOf(LARGER_170));
    assert.ok(Math.abs(width / height - 1162 / 646) < 0.002, `${width} / ${height}`);
    const [a4Width, a4Height] = pageShape(await pagesOf({ ...A4_LAYOUT }));
    assert.ok(Math.abs(a4Width / a4Height - 210 / 297) < 0.002);
    assert.deepEqual(pageShape([]), A4_SHAPE);
    assert.deepEqual(pageShape([{ width: 0, height: 0 }]), A4_SHAPE);
});

test("show({ screen }) marks the body and gives the pages' host their shape", async () => {
    const pages = await pagesOf(LARGER_170);
    const body = { attributes: new Set(), toggleAttribute(name, force) { force ? this.attributes.add(name) : this.attributes.delete(name); } };
    const host = { properties: new Map(), style: { setProperty: (name, value) => host.properties.set(name, value) } };
    markPageShape(body, host, pages, true);
    assert.ok(body.attributes.has("data-screen"));
    const [width, height] = pageShape(pages);
    assert.equal(host.properties.get("--page-ratio"), `${width} / ${height}`);
    markPageShape(body, host, [], false);
    assert.ok(!body.attributes.has("data-screen"), "the A4 pages again: no mark");
    assert.equal(host.properties.get("--page-ratio"), "210 / 297");
});

test("the Contents' pictures take the pages' shape", async () => {
    const pages = await pagesOf(LARGER_170);
    assert.equal(pictureHeight(160, pages), Math.round((160 * pages[0].height) / pages[0].width));
    assert.ok(Math.abs(pictureHeight(1162, pages) - 646) <= 1, "the room's own height at its width");
    assert.equal(pictureHeight(210, []), 297, "A4 before any page");
});

test("at 100 % an A4 page stands across the room upright and where «По ширине» says so, else whole in its height", () => {
    // What PageViewSettings.largerPage counts the per cent of «Ноты крупнее» from (LargerNotesTests.swift).
    const css = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    const width = (rule) => css.match(rule)?.[1].replace(/\s+/g, " ");
    const across = "calc(100vw - var(--polka-space-lg) * 2)";
    assert.equal(width(/@media \(orientation: portrait\) \{\s*body\[data-screen\]:not\(\[data-turning="pages"\]\) #pages \{ --page-w: ([^;]*);/), across, "«Лентой» upright, the larger notes");
    assert.equal(width(/@media \(orientation: portrait\) \{\s*#pages \{[^}]*--page-w: ([^;]*);/), across, "«Лентой» upright");
    assert.equal(width(/body\[data-turning="pages"\]\[data-size="width"\] #pages \{ --page-w: ([^;]*);/), across, "«По ширине»");
    assert.equal(width(/body\[data-turning="pages"\] #pages \{[^}]*--page-w: ([^;]*);/), `min(${across}, calc(var(--room-h) * var(--page-ratio)))`, "«Страница»");
    assert.match(width(/\n#pages \{[^}]*--page-w: ([^;]*);/), /^min\(.* \/ 2\), calc\(\(100vh - .*\) \* var\(--page-ratio\)\)\)$/, "«Лентой» in landscape");
    assert.match(width(/\[data-size="two"\] #pages \{[^}]*--page-w: ([^;]*);/), /^min\(.* \/ 2\), calc\(var\(--room-h\) \* var\(--page-ratio\)\)\)$/, "«Две рядом»");
});

test("score.css sizes every page by --page-ratio and shows pages for the screen in one column in «Лентой»", () => {
    const css = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    assert.deepEqual(css.match(/210 \/ 297/g), ["210 / 297"], "A4 only as --page-ratio's default");
    assert.match(css, /#pages \{[^}]*--page-ratio: 210 \/ 297;/);
    assert.match(css, /\.page \{[^}]*aspect-ratio: var\(--page-ratio\)/);
    const column = css.match(/body\[data-screen\]:not\(\[data-turning="pages"\]\) #pages \{([^}]*)\}/);
    assert.ok(column, "the rule for «Лентой» over pages for the screen");
    assert.match(column[1], /grid-template-columns: auto;/);
    assert.match(column[1], /--page-w: min\(calc\(100vw - var\(--polka-space-lg\) \* 2\), calc\(\(100vh - var\(--pad-top\) - var\(--pad-bottom\)\) \* var\(--page-ratio\)\)\);/);
    for (const rule of css.match(/--page-w: [^;]*;/g)) {
        if (rule.includes("100vh")) assert.match(rule, /var\(--page-ratio\)/, rule);
    }
});
