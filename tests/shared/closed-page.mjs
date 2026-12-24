// A page engraved by Verovio as the app engraves it, for the tests of closed notes (closed-notes.test.mjs,
// page-closed.test.mjs): two staves with a beam, a tuplet, a chord tied over the bar, a rest, a dynamic, a hairpin, a slur, a
// fermata, the pedal and a fingering digit; and its SVG read into elements that keep their classes and attributes, as the
// rule marks them. Nothing here is the product's. Needs the compiled modules (`dotnet build src/shared`).

import { A4_LAYOUT, NOTE_SPACING } from "../../src/shared/wwwroot/js/score/score-page.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

/** An SVG element as the rule reads it: its tag, attributes, children and classes. */
class Element {
    constructor(tagName, attributes) {
        this.tagName = tagName;
        this.attributes = attributes;
        this.children = [];
        const names = new Set((attributes.get("class") ?? "").split(/\s+/).filter(Boolean));
        this.classList = {
            contains: (name) => names.has(name),
            toggle: (name, on) => {
                const now = on ?? !names.has(name);
                if (now) names.add(name);
                else names.delete(name);
                return now;
            },
        };
    }

    get id() {
        return this.attributes.get("id") ?? "";
    }

    getAttribute(name) {
        return this.attributes.get(name) ?? null;
    }

    setAttribute(name, value) {
        this.attributes.set(name, value);
    }

    removeAttribute(name) {
        this.attributes.delete(name);
    }

    /** Every element below this one with the class `name`, in document order. */
    all(name) {
        return this.children.flatMap((child) => [...(child.classList.contains(name) ? [child] : []), ...child.all(name)]);
    }

    /** Where it is drawn on screen: the page's layout reads it; any box will do here. */
    getBoundingClientRect() {
        return { left: 0, top: 0, right: 100, bottom: 100, width: 100, height: 100 };
    }

    byId(id) {
        return this.id === id ? this : this.children.map((child) => child.byId(id)).find(Boolean) ?? null;
    }
}

/** Verovio's SVG read into elements (it is well-formed XML: tags and attributes are all the rule reads). */
export function parse(svg) {
    const top = new Element("#document", new Map());
    const open = [top];
    for (const [, closing, name, attributes, empty] of svg.matchAll(/<(\/?)([\w:-]+)([^>]*?)(\/?)>/g)) {
        if (closing) {
            open.pop();
            continue;
        }
        const element = new Element(name, new Map([...attributes.matchAll(/([\w:-]+)="([^"]*)"/g)].map((match) => [match[1], match[2]])));
        open.at(-1).children.push(element);
        if (!empty) open.push(element);
    }
    return top.children.find((child) => child.tagName === "svg");
}

const BEAM = `<beam><note xml:id="a1" dur="8" pname="c" oct="6" dots="1"/><note xml:id="a2" dur="16" pname="a" oct="5" accid="s"/></beam>`;
const MEI = `<?xml version="1.0" encoding="UTF-8"?>
<mei xmlns="http://www.music-encoding.org/ns/mei" meiversion="5.0"><meiHead><fileDesc><titleStmt><title>t</title></titleStmt><pubStmt/></fileDesc></meiHead>
<music><body><mdiv><score><scoreDef><staffGrp symbol="brace" bar.thru="true">
<staffDef n="1" lines="5" clef.shape="G" clef.line="2" meter.count="4" meter.unit="4"/>
<staffDef n="2" lines="5" clef.shape="F" clef.line="4" meter.count="4" meter.unit="4"/></staffGrp></scoreDef>
<section>
<measure n="1"><staff n="1"><layer n="1">
${BEAM}
<tuplet num="3" numbase="2" num.format="count"><note xml:id="a3" dur="8" pname="e" oct="5"/><note xml:id="a4" dur="8" pname="f" oct="5"/><note xml:id="a5" dur="8" pname="g" oct="5"><artic artic="acc"/></note></tuplet>
<chord xml:id="c_a6" dur="2"><note xml:id="a6" pname="c" oct="5" tie="i"/><note xml:id="a7" pname="e" oct="5"/></chord>
</layer></staff>
<staff n="2"><layer n="1"><note xml:id="b1" dur="4" pname="c" oct="2"/><rest xml:id="r1" dur="4"/><note xml:id="b2" dur="2" pname="e" oct="2"/></layer></staff>
<dynam xml:id="dyn" staff="1" place="below" tstamp="1">p</dynam>
<hairpin xml:id="cresc" form="cres" staff="1" place="below" tstamp="2" tstamp2="0m+4"/>
<slur xml:id="slur" staff="1" startid="#a1" endid="#a5"/>
<fermata xml:id="ferm" staff="1" place="above" tstamp="3"/>
<pedal xml:id="ped" staff="2" place="below" tstamp="1" dir="down"/>
<fing xml:id="fing-a1" startid="#a1" staff="1" place="above">3</fing>
</measure>
<measure n="2"><staff n="1"><layer n="1"><chord xml:id="c_a6-2" dur="1"><note xml:id="a6-2" pname="c" oct="5" tie="t"/><note xml:id="a7-2" pname="e" oct="5"/></chord></layer></staff>
<staff n="2"><layer n="1"><mRest xml:id="r2"/></layer></staff></measure>
</section></score></mdiv></body></music></mei>`;

const toolkit = new VerovioToolkit(await createVerovioModule());
toolkit.setOptions({ ...A4_LAYOUT, ...NOTE_SPACING, xmlIdSeed: 1 });
function engrave(mei) {
    if (!toolkit.loadData(mei)) {
        throw new Error(toolkit.getLog());
    }
    return toolkit.renderToSVG(1);
}

/** The page with another first beam: its notes, from `a1` on. */
export const withBeam = (notes) => engrave(MEI.replace(BEAM, `<beam>${notes}</beam>`));
/** The page engraved, as Verovio writes it for the app. */
export const svg = engrave(MEI);
/** Its timemap, with rests and measures, as Swift sends it to the page. */
export const timemap = toolkit.renderToTimemap({ includeRests: true, includeMeasures: true });
