// A stand-in for the iPad's score page in Node: just enough of a document, a window 400 by 800 and the app's message handler
// for the page's own modules (Scripts/score/ipad-page) to run as they are wired. Import it before them, then the modules by
// `module`. It has no pages and lays nothing out: a test that needs bars puts its own geometry in `state`.

/** The kit's sizes the page reads of its styles. */
const TOKENS = {
    "--h-touch": "44px", "--polka-measure-drag-start": "10px", "--polka-size-paper-margin": "44px", "--polka-size-hit-place-edge": "48px",
    "--polka-size-hit-cursor": "48px", "--polka-size-hit-staff": "14px", "--polka-size-hit-notehead": "14px",
    "--polka-measure-stylus-sign": "24px", "--polka-measure-stylus-page-waits": "2000ms", "--polka-measure-stylus-palm": "500ms",
};

/** An element just big enough for the page's modules: its listeners, looks and children; it is under no mark of the page's. */
export class Element {
    constructor() {
        Object.assign(this, { listeners: {}, children: [], dataset: {}, style: { setProperty() {} }, classList: { add() {}, remove() {}, toggle() {} }, scrollLeft: 0, scrollTop: 0 });
    }
    addEventListener(name, listener) {
        (this.listeners[name] ??= []).push(listener);
    }
    append(...children) {
        this.children.push(...children);
    }
    getBoundingClientRect() {
        return { left: 0, top: 0, right: 400, bottom: 800, width: 400, height: 800 };
    }
    closest() {
        return null;
    }
    cloneNode() {
        return new Element();
    }
    querySelectorAll() {
        return [];
    }
    querySelector() {
        return null;
    }
    replaceChildren() {}
    setAttribute() {}
    toggleAttribute() {}
    hasAttribute() {
        return false;
    }
    remove() {}
    animate() {
        return { cancel() {} };
    }
    removeAttribute() {}
}

/** The page's body, as high as its document, its document (`page`) and the document's root, in a view 400 by 800. */
export const body = new Element();
const root = Object.assign(new Element(), { clientWidth: 400, clientHeight: 800, scrollWidth: 400, scrollHeight: 800 });
body.getBoundingClientRect = () => ({ left: 0, right: root.scrollWidth, top: -window.scrollY, bottom: root.scrollHeight - window.scrollY, width: root.scrollWidth, height: root.scrollHeight });
/** What the page told the app, in order. */
export const posted = [];
export const page = Object.assign(new Element(), { body, documentElement: root, fonts: { status: "loaded" }, createElement: () => new Element(), createElementNS: () => new Element(), getElementById: () => new Element() });
Object.assign(globalThis, {
    Element, HTMLElement: Element, SVGElement: Element, document: page, getComputedStyle: () => ({ getPropertyValue: (name) => TOKENS[name] ?? "" }),
    // «Уменьшение движения»: nothing is drawn on its way here, the notes change at once.
    matchMedia: () => ({ matches: true }),
    MutationObserver: class { observe() {} disconnect() {} }, ResizeObserver: class { observe() {} }, requestAnimationFrame: () => 0, cancelAnimationFrame() {},
});
globalThis.window = Object.assign(new Element(), {
    innerWidth: 400, innerHeight: 800, scrollX: 0, scrollY: 0, setTimeout, clearTimeout, scrollTo() {}, cancelAnimationFrame() {}, requestAnimationFrame: () => 0,
    webkit: { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } },
});

/** A module of the page, compiled (`dotnet build src/shared`). */
export const module = (name) => import(`../../src/shared/wwwroot/js/score/ipad-page/${name}.js`);

/** An event given to what listens for it on `element`. */
export const send = (element, name, event) => (element.listeners[name] ?? []).forEach((listener) => listener(event));
