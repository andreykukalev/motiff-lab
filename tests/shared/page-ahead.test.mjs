// Tests for the next page's top half on the iPad's score page (Scripts/score/ipad-page/page-ahead.ts, v1.7 e-5): the copy
// of the next page brings nothing into the document that makes the browser work for every page of the piece again, so a
// turn with the half stays as quick on a long piece as on a short one (the spec score-reading §8, check 8; v1.7 r-1). Run
// in Node on the compiled module, over elements just big enough for the copy:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { pageCopy } from "../../src/shared/wwwroot/js/score/ipad-page/page-ahead.js";

/** An element that keeps its tag, attributes, parent and children, as much of the DOM as the copy uses. */
class Element {
    constructor(tag, attributes = {}, children = []) {
        this.tag = tag;
        this.attributes = { ...attributes };
        this.children = [];
        this.parent = null;
        children.forEach((child) => this.append(child));
    }

    append(child) {
        child.parent = this;
        this.children.push(child);
    }

    remove() {
        this.parent.children = this.parent.children.filter((child) => child !== this);
        this.parent = null;
    }

    removeAttribute(name) {
        delete this.attributes[name];
    }

    cloneNode() {
        return new Element(this.tag, this.attributes, this.children.map((child) => child.cloneNode(true)));
    }

    all() {
        return this.children.flatMap((child) => [child, ...child.all()]);
    }

    /** The three selectors the copy asks for; any other is a change the test should hear of. */
    querySelectorAll(selector) {
        if (selector === "style") {
            return this.all().filter((element) => element.tag === "style");
        }
        if (selector === "[id]") {
            return this.all().filter((element) => "id" in element.attributes);
        }
        throw new Error(`unexpected selector ${selector}`);
    }

    querySelector(selector) {
        assert.equal(selector, ":scope > svg");
        return this.children.find((child) => child.tag === "svg") ?? null;
    }
}

/** A page as Verovio engraves it, in its `.page`: the picture's id scopes its style, the glyphs' ids carry it too. */
function engravedPage() {
    return new Element("div", { class: "page", "data-page": "2" }, [
        new Element("svg", { id: "p2" }, [
            new Element("defs", {}, [new Element("g", { id: "E050-p2" })]),
            new Element("style", {}, []),
            new Element("svg", { class: "definition-scale" }, [
                new Element("style", {}, []),
                new Element("g", { id: "system-1", class: "system" }, [new Element("g", { id: "note-1", class: "note" }, [new Element("use", { href: "#E050-p2" })])]),
            ]),
        ]),
    ]);
}

test("the copy of the next page brings no style into the document: one would restyle every page of the piece", () => {
    const copy = pageCopy(engravedPage());
    assert.deepEqual(copy.querySelectorAll("style"), []);
});

test("the copy keeps its picture's id, by which the page's own style draws it, and no other", () => {
    const copy = pageCopy(engravedPage());
    assert.deepEqual(copy.querySelectorAll("[id]").map((element) => element.attributes.id), ["p2"]);
    assert.equal(copy.attributes["data-page"], "2", "its page number stays");
    assert.deepEqual(copy.all().filter((element) => element.tag === "use").map((element) => element.attributes.href), ["#E050-p2"], "its glyphs are the page's own");
});

test("the page is not changed by the copy", () => {
    const page = engravedPage();
    pageCopy(page);
    assert.equal(page.querySelectorAll("style").length, 2);
    assert.equal(page.querySelectorAll("[id]").length, 4);
});

