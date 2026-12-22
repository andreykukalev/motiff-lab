// What the tools of 2.0 stage 3 lay over the notes, as the app sends them to the score page (page-contract.ts types the
// commands that take them): the marks of the count (page-count.ts), the bars of «Сыграл иначе» (page-differs.ts) and the
// marks of «Аккорды по кругу» (page-chords.ts).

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
 * says (a chord's name, or «без имени»), whether the app named the chord, and whether it is the one sounding now.
 */
export interface PageRoundChord {
    tick: number;
    text: string;
    kind: "chord" | "unnamed";
    now: boolean;
}
