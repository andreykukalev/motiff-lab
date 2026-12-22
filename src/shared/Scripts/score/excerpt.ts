// Bars engraved on their own in a small view of the iPad (the start of a phrase in «Фразы», two places side by side:
// kit «Полка», «Знак своей фразы»; canvas F-04, F-07, B-21; brief 4.3.18, 4.6.8): the bars whose notes differ from the
// place beside them get a frame round them. Which bars differ is music-core's (`places.compare`); this only finds them
// in Verovio's SVG, in the order they were written, and frames them. The rules are free of the DOM, so Node tests them
// (tests/shared/excerpt.test.mjs); `frameBars` draws by them in the page PolkaNotesExcerptView loads.

/** A box in the SVG's own units, as `getBBox` gives it. */
export interface Box {
    x: number;
    y: number;
    width: number;
    height: number;
}

/** The bars to frame as the page is told them (`data-framed="3,4"`, from 0 in the excerpt's order): those the excerpt has, each once, in order. */
export function framedBars(list: string | undefined, count: number): number[] {
    const asked = (list ?? "").split(",").filter((entry) => /^\d+$/.test(entry.trim())).map((entry) => Number(entry));
    return [...new Set(asked)].filter((index) => index < count).sort((one, other) => one - other);
}

/**
 * The frames round the bars to frame: one round each run of neighbours on a system (`system`, each bar's own), as wide
 * as its bars (`bars`, their boxes in the excerpt's order) and as high as the system with `pad` over and under it.
 */
export function frames(framed: number[], bars: Box[], system: (index: number) => Box, pad: number): Box[] {
    const found: { last: number; system: Box; box: Box }[] = [];
    for (const index of framed) {
        const bar = bars[index]!;
        const line = system(index);
        const run = found.at(-1);
        if (run !== undefined && run.last === index - 1 && run.system.y === line.y && run.system.x === line.x) {
            run.box.width = bar.x + bar.width - run.box.x;
            run.last = index;
        } else {
            found.push({ last: index, system: line, box: { x: bar.x, y: line.y - pad, width: bar.width, height: line.height + 2 * pad } });
        }
    }
    return found.map((run) => run.box);
}

/**
 * Frames the bars the page's body names (`data-framed`) in the excerpt it holds: a `rect.differs` round each run of
 * them, in the SVG's own units, `pad` and `radius` pixels of the kit turned into them (excerpt.css gives the line).
 */
export function frameBars(page: Document, pad: number, radius: number): void {
    const inner = page.querySelector<SVGSVGElement>("svg.definition-scale");
    const outer = page.querySelector<SVGSVGElement>("body > svg");
    if (inner === null || outer === null) return;
    const bars = [...inner.querySelectorAll<SVGGraphicsElement>("g.measure")];
    const shown = outer.getBoundingClientRect().width;
    const units = shown > 0 ? inner.viewBox.baseVal.width / shown : 1;
    const system = (index: number): Box => (bars[index]!.closest<SVGGraphicsElement>("g.system") ?? bars[index]!).getBBox();
    const host = inner.querySelector("g.page-margin") ?? inner;
    for (const frame of frames(framedBars(page.body.dataset.framed, bars.length), bars.map((bar) => bar.getBBox()), system, pad * units)) {
        const rect = page.createElementNS("http://www.w3.org/2000/svg", "rect");
        rect.setAttribute("class", "differs");
        rect.setAttribute("x", String(frame.x));
        rect.setAttribute("y", String(frame.y));
        rect.setAttribute("width", String(frame.width));
        rect.setAttribute("height", String(frame.height));
        rect.setAttribute("rx", String(radius * units));
        host.append(rect);
    }
}

/**
 * The excerpt the page holds as a picture: a PNG (a data URL) `width` by `height` points at `scale` pixels to a point,
 * in the ink the stylesheet gives the notes and with nothing under them; null where the page holds no excerpt or
 * WebKit cannot draw it. The SVG is drawn on a canvas as an image of its own, so the page need not be on the screen
 * (a list's rows on the iPad show the picture: PolkaExcerptImages).
 */
export async function picture(page: Document, width: number, height: number, scale: number): Promise<string | null> {
    const outer = page.querySelector<SVGSVGElement>("body > svg");
    const view = page.defaultView;
    if (outer === null || view === null || !(width > 0 && height > 0 && scale > 0)) return null;
    // An image keeps no stylesheet: the notes' ink goes with the copy that is drawn.
    const ink = view.getComputedStyle(page.querySelector("svg.definition-scale") ?? outer).color;
    const copy = outer.cloneNode(true) as SVGSVGElement;
    (copy.querySelector<SVGSVGElement>("svg.definition-scale") ?? copy).setAttribute("style", `color: ${ink}; fill: ${ink}`);
    copy.setAttribute("width", String(width));
    copy.setAttribute("height", String(height));
    const image = new view.Image();
    const loaded = new Promise<boolean>((done) => {
        image.onload = () => done(true);
        image.onerror = () => done(false);
    });
    image.src = `data:image/svg+xml;charset=utf-8,${encodeURIComponent(new view.XMLSerializer().serializeToString(copy))}`;
    const canvas = page.createElement("canvas");
    canvas.width = Math.round(width * scale);
    canvas.height = Math.round(height * scale);
    const context = canvas.getContext("2d");
    if (context === null || !await loaded) return null;
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL("image/png");
}
