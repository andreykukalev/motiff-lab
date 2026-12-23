// «Знаки в тактах» (2.0 stage 3, brief 4.5.7: «каждое объяснение указывает, где знак стоит»; canvas B-107): which engraved
// element a sign music-core lists (`understand`'s "signs", each a kind) is on the page, so the app can frame it. Verovio
// draws each MEI element as a group classed by its name, a clef or an accidental with the SMuFL glyph it uses. Pure: the
// rule only; the page finds the elements (ipad-page/page-reading.ts). A kind this does not know frames nothing.

/** How a kind of sign is found among a bar's engraved elements. */
export interface SignLook {
    /** The class Verovio gives the element. */
    classes: string[];
    /** The SMuFL codes of its glyphs, where the class alone does not tell the kind ("E262", a sharp; an accent over or under the note). */
    glyphs?: string[];
    /** The words a `dir` writes, as music-core writes them ("cresc."): one class holds every word of the playing. */
    text?: string;
    /** Which way a hairpin opens: to the right it grows louder, to the left softer. */
    opens?: "right" | "left";
    /** At which end of its bar it stands: a repeat sign at the bar's left line or its right one. */
    at?: "left" | "right";
    /** Drawn where each line starts (a clef, the key signature in force), so looked for in the line's first bar too. */
    startsLine?: boolean;
}

const LOOKS = new Map<string, SignLook>(Object.entries({
    timeSignature: { classes: ["meterSig"], startsLine: true },
    treble: { classes: ["clef"], glyphs: ["E050"], startsLine: true },
    trebleOctave: { classes: ["clef"], glyphs: ["E052"], startsLine: true },
    bass: { classes: ["clef"], glyphs: ["E062"], startsLine: true },
    keySignature: { classes: ["keySig"], startsLine: true },
    sharp: { classes: ["accid"], glyphs: ["E262"] },
    flat: { classes: ["accid"], glyphs: ["E260"] },
    natural: { classes: ["accid"], glyphs: ["E261"] },
    doubleSharp: { classes: ["accid"], glyphs: ["E263"] },
    doubleFlat: { classes: ["accid"], glyphs: ["E264"] },
    rest: { classes: ["rest", "mRest"] },
    dot: { classes: ["dots"] },
    tie: { classes: ["tie"] },
    slur: { classes: ["slur"] },
    dynamics: { classes: ["dynam"] },
    crescendo: { classes: ["hairpin"], opens: "right" },
    diminuendo: { classes: ["hairpin"], opens: "left" },
    accent: { classes: ["artic"], glyphs: ["E4A0", "E4A1"] },
    fermata: { classes: ["fermata"] },
    pedal: { classes: ["pedal"] },
    metronome: { classes: ["tempo"] },
    triplet: { classes: ["tupletNum", "tuplet"] },
    chordName: { classes: ["harm"] },
    fingering: { classes: ["fing"] },
    crescendoWord: { classes: ["dir"], text: "cresc." },
    diminuendoWord: { classes: ["dir"], text: "dim." },
    ritardando: { classes: ["dir"], text: "rit." },
    accelerando: { classes: ["dir"], text: "accel." },
    aTempo: { classes: ["dir"], text: "a tempo" },
    repeatStart: { classes: ["barLine"], glyphs: ["E044"], at: "left" },
    repeatEnd: { classes: ["barLine"], glyphs: ["E044"], at: "right" },
    ending: { classes: ["ending"] },
}));

/** How the sign of `kind` is found on the page; null for a kind with no element of its own (a grace note, another group). */
export function signLook(kind: string): SignLook | null {
    return LOOKS.get(/^tuplet\d+$/.test(kind) ? "triplet" : kind) ?? null;
}

/** What the page reads of an engraved element to tell its sign. */
export interface SignDrawn {
    /** The glyphs it is drawn with (its `use` references). */
    hrefs: readonly string[];
    /** The words it writes. */
    text: string;
    /** The corners of the lines it is drawn with (its `polyline` points), x and y by turns. */
    points: readonly number[];
    /** The half of its bar it stands in. */
    at: "left" | "right";
}

/**
 * Whether the engraved element `drawn` is the sign `look` asks for: by its glyph (a sharp among accidentals, the accent
 * E4A0 or E4A1 among articulations, so never a staccato dot), by its words (one `dir` among the words of the playing), by
 * the bar line a repeat sign stands at and by the way a hairpin opens. An element that does not tell (a hairpin cut by the line's end) is not the sign, and nothing
 * is framed rather than the wrong sign (brief 4.5.7).
 */
export function showsSign(look: SignLook, drawn: SignDrawn): boolean {
    const glyphs = look.glyphs;
    return (glyphs === undefined || drawn.hrefs.some((href) => glyphs.some((glyph) => href.replace(/^#/, "").startsWith(glyph))))
        && (look.text === undefined || drawn.text.trim() === look.text)
        && (look.at === undefined || drawn.at === look.at)
        && (look.opens === undefined || hairpinOpens(drawn.points) === look.opens);
}

/** The way a hairpin drawn as two lines from one corner opens: its corner is the middle point; null for another shape. */
function hairpinOpens(points: readonly number[]): "right" | "left" | null {
    const [fromX, , cornerX, , toX] = points;
    if (points.length !== CORNERS * 2 || fromX === undefined || cornerX === undefined || toX === undefined) {
        return null;
    }
    if (cornerX < fromX && cornerX < toX) {
        return "right";
    }
    return cornerX > fromX && cornerX > toX ? "left" : null;
}

/** The points of a hairpin whole: its two ends and the corner between them. */
const CORNERS = 3;
