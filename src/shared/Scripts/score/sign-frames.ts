// «Знаки в тактах» (2.0 stage 3, brief 4.5.7: «каждое объяснение указывает, где знак стоит»; canvas B-107): which engraved
// element a sign music-core lists (`understand`'s "signs", each a kind) is on the page, so the app can frame it. Verovio
// draws each MEI element as a group classed by its name, a clef or an accidental with the SMuFL glyph it uses. Pure: the
// rule only; the page finds the elements (ipad-page/page-signs.ts). A kind this does not know frames nothing.

/** How a kind of sign is found among a bar's engraved elements. */
export interface SignLook {
    /** The class Verovio gives the element. */
    classes: string[];
    /** The SMuFL code of its glyph, where the class alone does not tell the kind ("E262", a sharp). */
    glyph?: string;
    /** Drawn where each line starts (a clef, the key signature in force), so looked for in the line's first bar too. */
    startsLine?: boolean;
}

const LOOKS = new Map<string, SignLook>(Object.entries({
    timeSignature: { classes: ["meterSig"], startsLine: true },
    treble: { classes: ["clef"], glyph: "E050", startsLine: true },
    trebleOctave: { classes: ["clef"], glyph: "E052", startsLine: true },
    bass: { classes: ["clef"], glyph: "E062", startsLine: true },
    keySignature: { classes: ["keySig"], startsLine: true },
    sharp: { classes: ["accid"], glyph: "E262" },
    flat: { classes: ["accid"], glyph: "E260" },
    natural: { classes: ["accid"], glyph: "E261" },
    doubleSharp: { classes: ["accid"], glyph: "E263" },
    doubleFlat: { classes: ["accid"], glyph: "E264" },
    rest: { classes: ["rest", "mRest"] },
    dot: { classes: ["dots"] },
    tie: { classes: ["tie"] },
    slur: { classes: ["slur"] },
    dynamics: { classes: ["dynam"] },
    crescendo: { classes: ["hairpin"] },
    diminuendo: { classes: ["hairpin"] },
    accent: { classes: ["artic"] },
    fermata: { classes: ["fermata"] },
    pedal: { classes: ["pedal"] },
    metronome: { classes: ["tempo"] },
    triplet: { classes: ["tupletNum", "tuplet"] },
    chordName: { classes: ["harm"] },
    fingering: { classes: ["fing"] },
    crescendoWord: { classes: ["dir"] },
    diminuendoWord: { classes: ["dir"] },
    ritardando: { classes: ["dir"] },
    accelerando: { classes: ["dir"] },
    aTempo: { classes: ["dir"] },
}));

/** How the sign of `kind` is found on the page; null for a kind with no element of its own (a grace note, another group). */
export function signLook(kind: string): SignLook | null {
    return LOOKS.get(/^tuplet\d+$/.test(kind) ? "triplet" : kind) ?? null;
}

/** Whether an engraved element drawn with the glyphs `hrefs` (its `use` references) is the sign `look` asks for. */
export function showsGlyph(look: SignLook, hrefs: readonly string[]): boolean {
    return look.glyph === undefined || hrefs.some((href) => href.replace(/^#/, "").startsWith(look.glyph ?? ""));
}
