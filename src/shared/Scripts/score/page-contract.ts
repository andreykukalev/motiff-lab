// The score page's contract (decision record 0031, steps 2 and 11): the functions the iPad app calls on the score page
// (`window.motiff`, Swift's PageCommand) with what each takes and answers, and the messages the page posts to the app
// (`webkit.messageHandlers.score`, Swift's PageEvent.Kind) with what each carries. The page (score/ipad-page) is typed
// against it. The names are tests/contracts/score-page.json, which tests/shared/score-page-contract.test.mjs checks
// against this file and the page, and ScorePageContractTests against Swift; Swift reads the payloads by hand.
import type { FallStop } from "./fall-sheet.js";
import type { DragMessage } from "../playback/playhead-drag.js";
import type { NumberedBar } from "./bar-numerals.js";
import type { ChordLegend } from "./chord-legend.js";
import type { BoundaryTap } from "./phrase-signs.js";
import type { BarFrame, InkPoint, MarkColour, MarkTool, PencilMark } from "./pencil-marks.js";
import type { InputRules } from "./input-rules.js";
import type { Rect } from "./page-reader.js";
import type { PageLabelMark, PageNote, PagePhraseMark, PagePlaceName } from "./page-sign-marks.js";
import type { PageCountMark, PageDifferBar, PageDoubt, PageRoundChord, PageTry, PageUnread } from "./page-tool-marks.js";
import type { Grip } from "./playheads.js";
import type { TimemapEntry } from "./score-timeline.js";
import type { FootLine } from "./cut-line.js";
import type { SelectionChange } from "../selection/selection-gesture.js";
import type { ScoreSelection } from "./selection-layer.js";
import type { SheetView } from "./sheet-stretch.js";
import type { ViewAnchor } from "./view-anchor.js";
import type { WholePiece, WholeSheet } from "./whole-piece.js";

/** A stretch of the piece in ticks, [start, end). */
export interface TickRange {
    start: number;
    end: number;
}

/** A point in the document's pixels. */
export interface PagePoint {
    x: number;
    y: number;
}

/** What `show`, `layout` and `inset` answer: how many bars the pages have and the first bar's staff space. */
export interface LaidOut {
    bars: number;
    space: number;
}

/** How a page came from one room to another: what of it was at (x, y) of the view is at (x * scale + move.x, y * scale + move.y) now. */
export interface PageMove {
    scale: number;
    x: number;
    y: number;
}

/** The sheet over the falling notes in `wide` and `tall` rooms: a tall one it always fills. */
export type FallShape = "wide" | "tall";

/** The sheet over the falling notes, all as shares of the room's width: how high one line and the two shown are, the highest room they have use of, the sheet's width now, and how wide it is in what room. */
export interface FallSheet {
    line: number;
    two: number;
    most: number;
    share: number;
    stops: FallStop[];
}

/** The pages under the reading line, from 1, and how many there are; 0 for none. */
export interface PagesInView {
    first: number;
    last: number;
    count: number;
}

/**
 * The selection Swift shows: its span, what a screen reader says for each handle, its hand, the notes picked, and the
 * own phrase it is or is a part of, whose parts' letters show (kit «Полка», «Части фразы»).
 */
export interface PageSelection extends ScoreSelection {
    picked?: string[];
    phrase?: number;
}

/**
 * The playback model under the modes: what sounds (the place, with the bar before it while «Такт до места» is on) and
 * Цикл; the bar before the place to draw while it sounds (`lead`, with its words, kit «Курсор звука, место и что
 * звучит», C-04) and the words beside the cursor while it is held (`words`). The app's session decides all of them; the
 * page only draws them.
 */
export interface PagePlayheads {
    selection: TickRange | null;
    loop?: boolean;
    lead?: PageLeadBar | null;
    words?: string | null;
}

/** The bar before the place while it sounds: its stretch and the words under it («такт до места»). */
export interface PageLeadBar extends TickRange {
    label: string;
}

/** A step of what the stylus leads. */
export type LeadStep = "down" | "move" | "up" | "cancel";

/** A highlight band in an ink. */
export interface PageHighlight extends TickRange {
    id: string;
    ink: string;
}

/**
 * A label over a bar: another version's, a draft's place (`place`), a приём's number (`technique`, its key) or a seam's
 * diamond (`seam`, its key), with its `state` (v1.1, ADR 0034), or an anchor's amber mark (`anchor`, its key, v1.2).
 */
export interface PageMarker {
    bar: number;
    tick: number;
    text: string;
    label: string;
    place?: boolean;
    technique?: string;
    seam?: string;
    anchor?: string;
    state?: string;
}

/** A place the app shows (page-rings.ts): its stretch of time and its notes, none for a phrase or a silence. */
export interface FactPlace {
    onset: number;
    end: number;
    noteIds?: string[];
}

/** A page as Contents' Pages tab shows it: its stretch of the piece and its picture as a PNG data URL ("" for none). */
export interface PageOutline extends TickRange {
    page: number;
    image: string;
}

/** What the eraser did: the marks it cut, whole, and the pieces left of them. */
export interface Rubbed {
    removed: readonly PencilMark[];
    added: readonly PencilMark[];
}

/** The functions of `window.motiff`, the app's PageCommand. */
export interface PageCommands {
    /** The pages and their timemap. `moves`: the same piece on other lines, which the notes seen now go to once `arriveLines` comes. */
    show(shown: { pages: string[]; timemap: TimemapEntry[]; moves?: boolean }): LaidOut;
    layout(): LaidOut;
    anchor(stroke: { points: InkPoint[]; tool: MarkTool; colour: MarkColour; width?: number }): PencilMark | Record<string, never>;
    rub(path: { points?: PagePoint[]; reach: number }): number;
    rubEnd(): Rubbed;
    input(rules: InputRules | null | undefined): void;
    draw(drawn: { marks?: PencilMark[] }): number;
    strokeShown(mark: { id: string }): Promise<boolean>;
    frames(): BarFrame[];
    inView(): PagesInView;
    select(chosen: PageSelection | null | undefined): number;
    menuSize(size: { width: number; height: number }): void;
    menuMoved(by: { dx?: number; dy?: number }): void;
    menuClosed(): void;
    pen(on: boolean): void;
    beats(given: { lines?: number[] | null }): void;
    inset(room: { bottom: number }): LaidOut;
    highlight(fact: { places?: FactPlace[]; scroll?: boolean }): number;
    /** Where the bookmarks start: a pencil flag stands at each, by the phrases' signs (page-phrases.ts), and `names`, the places the musician named, which stand by their names instead; answers how many flags are drawn. */
    bookmarks(given: { ticks?: number[]; names?: PagePlaceName[] }): number;
    clearLeft(drawer: { width?: number }): void;
    outline(size: { width: number }): Promise<PageOutline[]>;
    excerptPicture(excerpt: { svg: string; width: number; height: number; scale: number }): Promise<string>;
    wholePicture(sheet: WholeSheet & { scale: number }): Promise<WholePiece & { picture: string }>;
    showPage(shown: { page: number; instant?: boolean }): boolean;
    showTick(shown: { tick: number; instant?: boolean }): boolean;
    firstTickOn(on: { page: number }): number | null;
    placeAt(line: { y: number }): ViewAnchor | null;
    lineAt(place: unknown): number | null;
    standAt(place: unknown): boolean;
    reveal(shown: { start: number }): boolean;
    /** The sheet goes where the stretch would show, as by hand (page-sheet-view.ts); zoomed in, answers its new left and top, for Swift to move it. */
    showStretch(stretch: TickRange): boolean | PagePoint;
    /** The musician moves the sheet, not by a touch of it: what plays leaves it there until Play or the way back (page-sounding.ts). */
    byHand(): void;
    showStep(shown: { start: number }): boolean | PagePoint;
    notes(given: { notes?: PageNote[]; highlights?: PageHighlight[] }): number;
    /** The bars read with doubts and the pages of the PDF not read (page-doubts.ts, page-unread.ts). */
    checks(given: { doubtful?: PageDoubt[]; unread?: PageUnread[] }): number;
    /**
     * The musician's phrases drawn as pencil signs, and `end`, where the piece ends (the last barline, where a boundary
     * closes the last phrase); with `tool` the pencil's boundary tool is on, `bars` (each bar with its printed number
     * and its beats), `boundary` (a boundary's label) and `divide` («Разделить здесь») are its words (page-phrases.ts).
     */
    phraseMarks(given: { phrases?: PagePhraseMark[]; end?: number; tool?: boolean; bars?: NumberedBar[]; boundary?: string; divide?: string }): number;
    /** The system «Место не выбрано» offers to choose, its edges dashed (page-place-offer.ts); null takes them away. */
    placeOffer(given: { start: number; end: number } | null | undefined): boolean;
    /** The system `line` from the top of what belongs to it to its lowest ink, in the document's pixels (page-whole-line.ts). */
    wholeLine(of: { line: number }): FootLine | null;
    /** Whether the panels are away, so that no system is cut at the view's foot: clean paper lies over one that is (page-cut-line.ts). */
    onlyWholeLines(given: { on: boolean }): void;
    /** The labelled places, each drawn as a sign above its start (page-labels.ts); answers how many take a tap. */
    labelMarks(given: { labels?: PageLabelMark[] }): number;
    /** «Перенести» asks for a labelled place's new start: the next tap on the notes posts `labelMoved` (page-label-carry.ts), and `to`, the tick of a bar, does at once; null asks no longer. */
    moveLabel(place: (TickRange & { to?: number }) | null | undefined): void;
    /** What the stylus leads where it writes, an edge of the place by its ring, a label's word, the fill of bars in a `colour` ("none" takes it off) or a new place from anywhere (page-lead.ts); whether it has something. */
    lead(led: PagePoint & { what: "edge" | "label" | "fill" | "place"; step: LeadStep; colour?: string }): boolean;
    performance(version: { markers?: PageMarker[]; unheard?: string[]; artefacts?: string[]; taken?: number[] }): number;
    layers(given: { hidden?: string[] }): string[];
    playing(position: { tick: number; playing: boolean; follow?: boolean; auto?: boolean }): number | null;
    returnToPlayhead(): boolean;
    mode(chosen: { name: string | null | undefined }): void;
    playheads(model: PagePlayheads | null | undefined): void;
    writing(stroke: { on: boolean }): void;
    /** The stylus lifted where it came down: a sign, or a note that waits for its digit, is pressed there as by a finger (page-stylus.ts); whether one was. */
    pressSign(at: PagePoint): boolean;
    /** The bar at a point, or the nearest to it («Заметка» of the stylus' palette; page-stylus.ts); null with no notes. */
    barAt(at: PagePoint): TickRange | null;
    /** A finger touched the page here, by the kit's limit for a slip (Swift's SheetTouch): a tap, if it has not been one yet and no gesture took it (page-touch.ts); `held`, of the notes and never of the empty paper. */
    touched(at: PagePoint & { held: boolean }): void;
    /** Whether a point is on the empty paper, where a dot of the stylus takes the panels away as a finger's tap does (page-stylus.ts). */
    onPaper(at: PagePoint): boolean;
    /** No card shows at the mark the page follows any more (r-1): it stops telling where the mark is (`markMoved`). */
    markForgotten(): void;
    /** «Вид страницы» for the screen's shape (0036 section 3): how the pages turn and their size (page-turn.ts). */
    pageView(chosen: { turning?: string; size?: string; ahead?: boolean; fall?: string }): void;
    /** The two lines on the screen that are to stand over the falling notes, the upper one with the bar at `at` where it is told (page-fall-sheet.ts); null with no notes. */
    fallLines(asked: { at?: number }): FallSheet | null;
    /** A finger holds the edge of their panel (`on`), and the notes are laid out once, or it let go; `stand`: the lines told last are to stand whole at the height there is. */
    fallHold(asked: { on: boolean; stand?: boolean }): FallSheet | null;
    /** The app gives the notes another room next and moves them there itself: where the page stands is noted (page-motion.ts). */
    leave(): void;
    /** Once the notes stand in the room given since `leave`: how their page came there; null where no page was in view. `more`: the way goes on with another call. */
    arrive(asked: { more: boolean }): Promise<PageMove | null>;
    /** The pages shown have all their marks: the notes stand with the line worked on at its height, else at the place given (a ViewAnchor), and go there (page-lines-motion.ts). False where they do not move from the pages before. */
    arriveLines(place?: unknown): boolean;
    /** «По страницам»: `by` views forward (1) or back (-1), or the view shown again whole (0); true when the page moved. */
    turn(turned: { by: number }): boolean;
    /** «По страницам»: the piece's first screen, or its last (page-ends.ts). */
    showEnd(end: { last: boolean }): void;
    /** Concert mode (0036 section 4): only the pages and the player's marks (page-concert.ts). */
    concert(chosen: { on: boolean }): void;
    /** The eye of the top bar (page-notes-only.ts): only the notes, the handwriting and the musician's own digits. */
    notesOnly(chosen: { on: boolean }): void;
    /** The guitar view (0038, v1.9 и-1): its chord legend, the count of its chord names and those uncertain (page-guitar.ts);
     * in a guitar draft (и-4) the notes the player put on another string, `moved`. */
    guitar(chosen: { on: boolean; legend?: ChordLegend | null; chords?: number; uncertain?: number[]; moved?: string[] }): void;
    /** Piano fingering (ADR 0039, 2.0 stage 3; page-fingering.ts), drawn over the notes: which `notes` a tap on their
     * notehead or digit names (all with the fingers' tool, the place's with «Пальцы» open), the musician's `own` digits and the
     * `suggested` ones by note, and the note `picked` for a digit. */
    fingering(shown: { notes: "all" | string[]; own?: NoteText[]; suggested?: NoteText[]; picked?: string | null }): void;
    /** The player's ink hidden, not deleted, while the notes shown are not the written ones (v1.10: a guitar version, the
     * piece in another key), as the strokes lie over the written notes (page-ink-hidden.ts). */
    inkHidden(chosen: { on: boolean }): void;
    /** Closed notes (v1.18 «Сначала сам», page-closed.ts): the piece's notes `notes` hidden in the stretch [start, end), none
     * for nothing closed. Answers how many engraved notes hide. */
    closed(chosen: { notes?: string[]; start?: number; end?: number }): number;
    /** «Счёт над нотами» (brief 4.4.14, page-count.ts): the count as music-core gives it (`rhythm.count`), each mark
     * over the top staff at its tick; none takes it away. With `top` («Начало страницы») only the page's first system is counted, in
     * «Лентой» the top one on the screen, and each of the `changes`' systems from the change on. Answers how many marks it placed. */
    count(shown: { marks?: PageCountMark[]; changes?: number[]; top?: boolean }): number;
    /** «Сыграл иначе» (2.0 stage 3, page-differs.ts): the bars of the place open after a try, each with whether the musician
     * marked it, none for no marks; `word` is what a marked bar shows («иначе»). Answers how many marks are drawn. */
    differs(given: { bars?: PageDifferBar[]; word?: string }): number;
    /** «Названия» (canvas IN-28, page-reading.ts): the notes' names, each at its note; none for none. */
    noteNames(shown: { names?: NoteText[] }): void;
    /** «Знаки» (canvas IN-31, page-signs.ts): the signs whose rows show, of the place [start, end), so a tap on one means its
     * row (`sign`); none for none. Answers a picture of each, at most `width` by `height` points, null where there is none. */
    signs(shown: { signs?: ListedSign[]; start?: number; end?: number; width?: number; height?: number; scale?: number }): Promise<(string | null)[]>;
    /** The sign of `kind` (music-core's, `understand`) in the bar at `tick`
     * framed and brought into view; no kind for none. Answers whether it was found on the pages. */
    signFrame(sign: { kind?: string | null; tick?: number | null; reveal?: boolean }): boolean;
    /** «Аккорды по кругу» (brief 4.4.15, page-chords.ts): the round's marks over their bars while it sounds; none takes them
     * away. Answers how many marks it placed. */
    chords(shown: { marks?: PageRoundChord[] }): number;
    /** The trace of the musician's work (brief 4.3.16, page-trace.ts): the stretches worked at, a dotted line under each
     * while the musician asks to see them; none takes it away. Answers how many lines it drew. */
    trace(shown: { places?: TickRange[] }): number;
    /** The places a question to the assistant is about (canvas NT-14, page-asked.ts), filled as the chosen place is; none takes
     * them away. Answers how many bands it drew. */
    asked(shown: { places?: TickRange[] }): number;
    /** The tries that stand in the notes shown (brief 4.10.24, page-tries.ts): a plate at the start of each and a dashed line
     * round its bars; none takes them away. Answers how many plates it drew. */
    tries(shown: { tries?: PageTry[] }): number;
}

/** A sign of the open place: its kind (music-core's) and the tick of the bar it is first drawn in; none for one each line starts with. */
export interface ListedSign {
    kind: string;
    tick?: number | null;
}

/** A short text at a note: a finger's digit, a note's name. */
export interface NoteText {
    id: string;
    text: string;
}

/** Each message the page posts, by its kind (its one key), and what that key carries: the app's PageEvent.Kind. */
export interface PageEvents {
    /** `end`: a turn forward has nowhere to go (page-ends.ts). */
    pages: PagesInView & { end: boolean };
    /** The bars were laid out, by `show`, a new width, size or room: `frames` tells where they are now. After the marks placed on them. */
    laid: true;
    /** Where Swift's selection menu goes, in window pixels; null for none. */
    menu: { left: number; top: number; below: boolean } | null;
    /** A span chosen: by bars, by beats (`beats`) or by places on the notes (`places`), both hands; `led` by the stylus, which the app hears (`lead`). */
    chosen: TickRange & { how: SelectionChange; gesture: string; beats?: true; places?: true; led?: true };
    cleared: { gesture: string };
    /** A note head tapped: the piece's note's id, a tied note's later piece and a tablature's note as their note. */
    picked: { id: string; how: SelectionChange; gesture: string };
    /** The selection's band, in the document's pixels; null for none. */
    zoomSelection: Rect | null;
    bar: TickRange;
    noteMarker: string | undefined;
    /** Where the rings of the place's edges are, in the document's pixels; none while they do not show. */
    handles: PagePoint[];
    /** A finger or the stylus came on an edge of the place: its rings show. */
    edgeTouched: true;
    /** The bar the playhead is in while it is out of sight, -1 when it is back. */
    playheadAway: number;
    /** What of the piece the screen shows (page-sheet-view.ts), whenever that changes. */
    sheet: SheetView;
    /** Over the falling notes: the line the musician scrolled to, by its first bar, while the cursor's is out of sight; null while it is not. */
    fall: { tick: number | null };
    /** The number of a bar read with doubts touched: the bar's printed number; or the button of pages not read: the first. */
    checkFlag: number;
    unreadPage: number;
    /** A bar's «сыграл иначе» mark touched: the bar's printed number. */
    differBar: number;
    /** A label over a bar tapped: its bar, with where it is (`MarkerTap`). */
    performanceBar: number;
    /** A phrase's number tapped: the phrase's number. */
    phraseMark: number;
    /** A part's letter tapped: its phrase's number and the part's place in it, from 0. */
    partMark: { phrase: number; part: number };
    /** The name of a place tapped over its start: the place (ticks). */
    placeMark: { onset: number; end: number };
    /** The sign of a place's labels tapped: the place (ticks), with where the sign is, its right edge too (`MarkPlace`). */
    labelMark: MarkPlace & { onset: number; end: number; right: number };
    /** Where the signs of the labelled places are after each drawing of them, their touch targets in the document's pixels. */
    labelSpots: PageLabelSpot[];
    /** The labels of a place led `to` another one, or their sign within its own (page-label-carry.ts). */
    labelMoved: { onset: number; end: number } & ({ to: { onset: number; end: number } } | { sign: { tick: number; above: number } });
    /** A tap of the pencil's boundary tool: a boundary to set at a tick, or the one there to take away. */
    phraseBoundary: BoundaryTap;
    /** A boundary dragged with the pencil's tool and let go: the tick it stood at and the tick it goes to. */
    phraseMoved: { from: number; to: number };
    place: TickRange;
    heads: Grip[];
    drag: DragMessage;
    blank: true;
    /** The plate of a try that stands in the piece touched, by where the try starts: `back`, its button that puts back what is written. */
    standingTry: { onset: number; back: boolean };
    /** A gesture that chooses a place opened the eye (page-notes-only.ts). */
    eyeOpened: true;
    coloured: TickRange;
    /** A guitar version's tablature note tapped (v1.9 и-3): the piece's note it stands for, with where it is (`MarkPlace`). */
    tabNote: string;
    /** A guitar version's chord name tapped: its place among the answer's chords, with where it is (`MarkPlace`). */
    chordName: number;
    /** A notehead tapped while the page takes them (`fingering`): the note's id, with where it is (`MarkPlace`). */
    finger: string;
    /** A sign listed tapped in the notes (`signs`): its place among them, and the tick of the bar it stands in. */
    sign: { index: number; tick: number };
    /** The mark whose card Swift shows (a `performanceBar`, `tabNote` or `chordName`) moved: where it is now, in the web view's points (r-1). */
    markMoved: MarkPlace;
    /** That mark has left the visible part of the page (playback turned the page): its card closes (v1.4 a-1). */
    markAway: true;
    /** The next page's top half shown over the page («Половина страницы заранее»), in the document's pixels; null for none. */
    ahead: Rect | null;
}

/** Where the sign of a labelled place (ticks) takes its tap, in the document's pixels. */
export type PageLabelSpot = Rect & { onset: number; end: number };

/** Where a mark is, in the web view's points (`windowPoint`): its left, and its top and bottom, so a card opens under it or above it. */
export interface MarkPlace {
    left: number;
    top: number;
    bottom: number;
}

/** Where a tapped label over a bar is (`MarkPlace`), and a draft's приём number's, seam's or anchor's key. */
export interface MarkerTap extends MarkPlace {
    technique?: string;
    seam?: string;
    anchor?: string;
}

/** A message the page posts: one kind with what it carries; a mark whose card opens at it with where the mark is. */
export type PageMessage = {
    [Kind in keyof PageEvents]: { [Key in Kind]: PageEvents[Kind] } & (Kind extends "performanceBar" | "tabNote" | "chordName" | "finger" ? MarkerTap : unknown);
}[keyof PageEvents];

declare global {
    interface Window {
        motiff: PageCommands;
        webkit?: { messageHandlers?: { score?: { postMessage(message: PageMessage | "ready"): void } } };
    }
}
