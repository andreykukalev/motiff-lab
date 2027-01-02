// What the tools of 2.0 stage 3 lay over the notes, as the app sends them to the score page (page-contract.ts types the
// commands that take them): the marks of the count (page-count.ts), the bars of «Сыграл иначе» (page-differs.ts), the
// marks of «Аккорды по кругу» (page-chords.ts), the tries that stand in the piece (page-tries.ts) and what was read from a PDF with doubts or not at all (page-doubts.ts,
// page-unread.ts).

/** A mark of the count over the notes: the tick it stands at, what it says, and whether it is a beat's number, the
 * half between two beats or a smaller part. */
export interface PageCountMark {
    at: number;
    text: string;
    kind: "beat" | "half" | "part";
}

/**
 * A bar of the place whose notes are open after a try (brief 4.9.4): its start, its printed number, whether the musician
 * marked it «сыграл иначе», and what a screen reader says of its mark.
 */
export interface PageDifferBar {
    tick: number;
    bar: number;
    on: boolean;
    label: string;
}

/**
 * A mark of «Аккорды по кругу» over the notes (brief 4.4.15, page-chords.ts): the tick of the bar it stands over, what it
 * says (a chord's name, or «без имени»), whether the app named the chord or the musician did, and whether it is the one sounding now.
 */
export interface PageRoundChord {
    tick: number;
    text: string;
    kind: "chord" | "own" | "unnamed";
    now: boolean;
}

/**
 * A try that stands in the piece in the place of what is written (brief 4.10.24, page-tries.ts): its bars, the word «проба»
 * and its name for the plate, and what a screen reader says of the plate, which opens the draft, and of its button back.
 */
export interface PageTry {
    onset: number;
    end: number;
    word: string;
    name: string;
    open: string;
    back: string;
}

/** A bar whose notes may be read wrong: its start, its printed number, and what a screen reader says of the number
 * that opens it in the PDF; no label where there is no PDF to open. */
export interface PageDoubt {
    tick: number;
    bar: number;
    label?: string;
}

/**
 * Pages of the PDF not read, in their place before the bar that starts at `tick`, or `after` the last: their words, the
 * button that opens the PDF at the first of them (`page`), and the picture of that page, as a data URL.
 */
export interface PageUnread {
    page: number;
    tick: number;
    after: boolean;
    title: string;
    text: string;
    open?: string;
    picture?: string;
}
