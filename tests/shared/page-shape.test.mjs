// The shape of the score's pages on the iPad (Scripts/score/page-shape.ts): read from the pages Verovio laid out, set on
// the document by `show`, taken by the Contents' pictures, and used by Web/score.css for every page's size.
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
/** A sheet of another shape than A4, wider than it is high. */
const WIDE = { ...A4_LAYOUT, pageWidth: 3142, pageHeight: 1747 };

/** The pages Verovio lays Für Elise out on with `options`, as the page reads them. */
async function pagesOf(options) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions(options);
    assert.ok(toolkit.loadData(readFileSync(new URL("tests/contracts/elise.musicxml", root), "utf8")));
    return Array.from({ length: toolkit.getPageCount() }, (_, index) => readPage(toolkit.renderToSVG(index + 1), index + 1));
}

test("the pages have the shape of the sheet they were laid out on, and none read yet A4's", async () => {
    const [width, height] = pageShape(await pagesOf(WIDE));
    assert.ok(Math.abs(width / height - 3142 / 1747) < 0.002, `${width} / ${height}`);
    const [a4Width, a4Height] = pageShape(await pagesOf({ ...A4_LAYOUT }));
    assert.ok(Math.abs(a4Width / a4Height - 210 / 297) < 0.002);
    assert.deepEqual(pageShape([]), A4_SHAPE);
    assert.deepEqual(pageShape([{ width: 0, height: 0 }]), A4_SHAPE);
});

test("the pages' host has their shape, and A4's again with none", async () => {
    const pages = await pagesOf(WIDE);
    const host = { properties: new Map(), style: { setProperty: (name, value) => host.properties.set(name, value) } };
    markPageShape(host, pages);
    const [width, height] = pageShape(pages);
    assert.equal(host.properties.get("--page-ratio"), `${width} / ${height}`);
    markPageShape(host, []);
    assert.equal(host.properties.get("--page-ratio"), "210 / 297");
});

test("the Contents' pictures take the pages' shape", async () => {
    const pages = await pagesOf(WIDE);
    assert.equal(pictureHeight(160, pages), Math.round((160 * pages[0].height) / pages[0].width));
    assert.ok(Math.abs(pictureHeight(3142, pages) - 1747) <= 1, "the sheet's own height at its width");
    assert.equal(pictureHeight(210, []), 297, "A4 before any page");
});

test("a page stands across the room upright and where «По ширине» says so, else whole in its height", () => {
    const css = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    const width = (rule) => css.match(rule)?.[1].replace(/\s+/g, " ");
    const across = "calc(100vw - var(--polka-space-lg) * 2)";
    assert.equal(width(/@media \(orientation: portrait\) \{\s*#pages \{[^}]*--page-w: ([^;]*);/), across, "«Лентой» upright");
    assert.equal(width(/body\[data-turning="pages"\]\[data-size="width"\] #pages \{ --page-w: ([^;]*);/), across, "«По ширине»");
    assert.equal(width(/body\[data-turning="pages"\] #pages \{[^}]*--page-w: ([^;]*);/), `min(${across}, calc(var(--room-h) * var(--page-ratio)))`, "«Страница»");
    assert.match(width(/\n#pages \{[^}]*--page-w: ([^;]*);/), /^min\(.* \/ 2\), calc\(\(100vh - .*\) \* var\(--page-ratio\)\)\)$/, "«Лентой» in landscape");
    assert.match(width(/\[data-size="two"\] #pages \{[^}]*--page-w: ([^;]*);/), /^min\(.* \/ 2\), calc\(var\(--room-h\) \* var\(--page-ratio\)\)\)$/, "«Две рядом»");
});

test("score.css sizes every page by --page-ratio", () => {
    const css = readFileSync(new URL("src/ipad/App/Web/score.css", root), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    assert.deepEqual(css.match(/210 \/ 297/g), ["210 / 297"], "A4 only as --page-ratio's default");
    assert.match(css, /#pages \{[^}]*--page-ratio: 210 \/ 297;/);
    assert.match(css, /\.page \{[^}]*aspect-ratio: var\(--page-ratio\)/);
    for (const rule of css.match(/--page-w: [^;]*;/g)) {
        if (rule.includes("100vh")) assert.match(rule, /var\(--page-ratio\)/, rule);
    }
});
