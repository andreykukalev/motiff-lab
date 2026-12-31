// The musician's own signs over the notes, as the app sends them to the score page (page-contract.ts types the commands that
// take them): the phrases with their parts (page-phrases.ts), the places the musician named (page-place-names.ts) and the labels of приёмы (page-labels.ts).

/**
 * One of the musician's own phrases on the sheet (kit «Полка», «Знак своей фразы»): its number, where it starts and
 * ends (ticks), its name, what a screen reader says of its number, and its parts when it is divided.
 */
export interface PagePhraseMark {
    number: number;
    tick: number;
    end: number;
    name?: string;
    label: string;
    parts?: PagePhrasePart[];
}

/** A part of a phrase: its place in the phrase (from 0), its letter, where it starts and what a screen reader says. */
export interface PagePhrasePart {
    index: number;
    letter: string;
    tick: number;
    label: string;
}

/**
 * A place that carries labels of приёмы (kit «Полка», «Метки приёмов»): where it starts and ends (ticks), the words its
 * sign shows («перелёт левой · сексты +1») and what a screen reader says of it.
 */
export interface PageLabelMark {
    onset: number;
    end: number;
    text: string;
    label: string;
    /** Where the musician led the sign: its left end over a tick, and its top over its system's top line, in hundredths of a staff space; none where the page puts it. */
    sign?: { tick: number; above: number };
}

/** A place the musician named that is no own phrase (kit «Полка», «Имя места»): where it starts and ends (ticks), its name and what a screen reader says of it. */
export interface PagePlaceName {
    onset: number;
    end: number;
    name: string;
    label: string;
}

/** A margin note over its bars, numbered in score order; `open`, its words are open beside the notes. */
export interface PageNote {
    id: string;
    tick: number;
    end: number;
    number: number;
    label: string;
    open?: boolean;
}
