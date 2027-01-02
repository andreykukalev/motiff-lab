// The player's glossary (docs/glossary.md, v1.11 plan item 4): no interface text the iPad bundles, in Russian or in
// English, says a word of its «Never say» column that its spelling alone tells apart: a second name for the roll, the
// playhead, Focus or the piece map, a mouse's word, an internal one, or a place called learned (v1.16: the path memory
// says where the player worked, never how well). A text that must keep such a word is listed with why.
//   node --test tests/shared

import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { test } from "node:test";

const swiftDir = new URL("../../src/ipad/App/MotiffLab/", import.meta.url);
const shared = new URL("../../src/shared/wwwroot/i18n/", import.meta.url);
const read = (url) => JSON.parse(readFileSync(url, "utf8"));
const folderFiles = readdirSync(swiftDir, { recursive: true }).filter((file) => /\.(?:en|ru)\.json$/.test(file));
/** Every interface text as [language, key, text], the shared pair's and each feature folder's. */
const texts = ["en", "ru"].flatMap((language) => [
    new URL(`${language}.json`, shared),
    ...folderFiles.filter((file) => file.endsWith(`.${language}.json`)).map((file) => new URL(file, swiftDir)),
].flatMap((url) => Object.entries(read(url)).map(([key, text]) => [language, key, text])));

/** The words never said, as the glossary's column names them, each with the glossary's word instead. */
const NEVER = {
    ru: [
        [/пиано-ролл|фортепианн\S* ролл/i, "«ролл»"],
        [/плейхед/i, "«курсор»"],
        [/разверн/i, "«Фокус»"],
        [/щёлк|щелк|щелч|наведите/i, "«коснитесь», «проведите»"],
        [/меню выделения/i, "the selection's actions in the bottom shelf"],
        [/«Исследовать»/, "«Инсайты»"],
        [/ДНК/, "«Карта пьесы»"],
        [/выучен|освоен/i, "«здесь вы работали»: a place worked at, never how well"],
        [/фрагмент/i, "«отрывок», «выделение»"],
        [/пальцовк/i, "«аппликатура»"],
        [/партитур/i, "«ноты»"],
    ],
    en: [
        [/piano[- ]?roll/i, "lanes"],
        [/\bcursor/i, "playhead"],
        [/\bexpand/i, "Focus"],
        [/\bclick(?:ed|ing)?\b|\bhover/i, "tap, drag"],
        [/selection menu/i, "the selection's actions"],
        [/\bExplore\b/, "Insights"],
        [/\bDNA\b/, "Piece map"],
        [/\blearn(?:ed|t)\b|\bmastered\b/i, "\"you worked here\": a place worked at, never how well"],
        [/recognition server/i, "scan server"],
        [/\bmeasures?\b/i, "bar"],
    ],
    both: [[/music-core|\bAPI\b|\bfacade\b|\bhomr\b|copisteria/i, "the player's words: the app, Motiff Lab's server"]],
};
/** Texts that keep such a word, with why. */
const ALLOWED = new Map([
    ["polkaPiece.metronome.what", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.when", "the metronome's own sound, not a mouse's word: the canvas's words (IN-27)"],
    ["polkaPiece.metronome.sense", "the metronome's own sound, not a mouse's word"],
    ["polkaPiece.metronome.silence", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.silence.note", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.clickBars", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.clickBars.caption", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPdf.metronome.clicks", "the metronome's own sound, not a mouse's word: the canvas's words (PD-12)"],
    ["polkaPdf.metronome.silence", "the metronome's own sound, not a mouse's word: the canvas's words (PD-12)"],
    ["polkaPiece.takes.click", "the metronome's own sound, not a mouse's word: the brief's words (4.9.6; canvas B-48)"],
]);

const breaks = (language, text) =>
    [...NEVER[language], ...NEVER.both].filter(([word]) => word.test(text)).map(([word, instead]) => `${word} → ${instead}`);

test("no interface text says a word the player's glossary never says", () => {
    assert.ok(texts.length > 1000, `only ${texts.length} texts found: the files moved`);
    const said = texts
        .filter(([, key]) => !ALLOWED.has(key))
        .flatMap(([language, key, text]) => breaks(language, text).map((word) => `${language} ${key}: ${word}`));
    assert.deepEqual(said, [], "say the glossary's word (docs/glossary.md), or list the text in ALLOWED with why");
});

test("every text allowed a never-said word still says one, so the list keeps no text that no longer needs it", () => {
    const needless = [...ALLOWED.keys()].filter((key) => !texts.some(([language, at, text]) => at === key && breaks(language, text).length));
    assert.deepEqual(needless, []);
});

/**
 * The texts that name Motiff Lab's own server, which saves projects online and relays the assistant (docs/glossary.md):
 * none of the screens of version 2.0 so far.
 */
const MOTIFF_SERVER_TEXTS = new Set([]);
const namesMotiffServer = (text) => /сервер\S*\s+\{app\}|\{app\}(?:'s)? server/i.test(text);

test("only the saving and assistant texts name Motiff Lab's server; scanning says the scan server", () => {
    const named = texts.filter(([, , text]) => namesMotiffServer(text)).map(([language, key]) => `${language} ${key}`);
    const expected = [...MOTIFF_SERVER_TEXTS].flatMap((key) => ["en", "ru"].map((language) => `${language} ${key}`));
    assert.deepEqual(named.sort(), expected.sort(), "«сервер распознавания Motiff Lab» / \"Motiff Lab's scan server\" where a file is read");
});

/**
 * A bar's number is never written with the word «такт» on the screen (kit «Полка», «Такты числами»; Andrei, 22.12): the
 * screen writes «8.», «5–8», «6.2», the same in English, and Swift's `BarSpan.text` and `BarBeat.text` make them
 * (BarCaptionsTests). The word with a number stays only in what VoiceOver says, listed here with where it is said.
 */
const SPOKEN_BARS = new Map([
    ["bars.one", "BarSpan.words, VoiceOver's words of a bar"],
    ["bars.range", "BarSpan.words, VoiceOver's words of a stretch of bars"],
    ["bars.since", "BarSpan.words, VoiceOver's words of the bar a stretch starts in"],
    ["notes.at", "BarBeat.words, VoiceOver's words of a position"],
    ["polkaPiece.barCount.one", "the strip's value and the place panel's hints for VoiceOver"],
    ["polkaPiece.barCount.few", "the strip's value and the place panel's hints for VoiceOver"],
    ["polkaPiece.barCount.many", "the strip's value and the place panel's hints for VoiceOver"],
    ["polkaPiece.lines.barsFrom.one", "how many bars the lines of «Обычно» have, no bar's number"],
    ["polkaPiece.lines.barsFrom.few", "how many bars the lines of «Обычно» have, no bar's number"],
    ["polkaPiece.lines.barsFrom.many", "how many bars the lines of «Обычно» have, no bar's number"],
    ["polkaDraft.bars.one", "how many bars a try has, for VoiceOver"],
    ["polkaDraft.bars.few", "how many bars a try has, for VoiceOver"],
    ["polkaDraft.bars.many", "how many bars a try has, for VoiceOver"],
    ["polkaRecording.read.bar.spoken", "VoiceOver's label of a card of a recording's segment (PolkaRecordingReadBars)"],
    ["polkaPiece.fromBar", "the hint of «+1 перед местом» for VoiceOver"],
    ["polkaPiece.addBar.hint", "VoiceOver's hint of «+1 после места»"],
    ["polkaPiece.takes.from.spoken", "VoiceOver's words of «с 6.», where a take with no place begins"],
    ["polkaPiece.toolsLine.from.spoken", "VoiceOver's words of «с 6. и до конца» on a tool's card"],
    ["polkaDraft.chord.of", "VoiceOver's words of a chord's sign over a try"],
    ["polkaDraft.chord.change", "VoiceOver's words of a chord's sign over a try that a tap changes"],
    ["closed.differs.on", "the aria-label of the page's mark under a bar"],
    ["closed.differs.off", "the aria-label of the page's mark under a bar"],
    ["drafts.techniqueLabel", "the aria-label of the page's number of a technique"],
    ["drafts.seamLabel", "the aria-label of the page's mark of a seam"],
    ["drafts.anchorLabel", "the aria-label of the page's mark of an anchor"],
    ["performance.markerLabel", "the aria-label of the page's marker of a version"],
]);
/** Words the shelf and «Инструменты» write on the screen, the places the kit and the canvas give the word to («Порядок на полке, 1194», «Кнопка возврата»; canvas NT-02, NE-27, EV-01, TL-03). */
const ON_THE_SHELF = new Map([
    ["polkaPiece.place.bars", "the place in the middle of the shelf, «Такты 4–8»"],
    ["polkaPiece.place.bar", "the place in the middle of the shelf, «Такт 22»"],
    ["polkaPiece.wayBack.bars", "the way back, «Назад к тактам 4–8»"],
    ["polkaPiece.wayBack.bar", "the way back, «Назад к такту 25»"],
    ["polkaPiece.tools.chosen.bars", "under the header of «Инструменты», «Выбрано: такты 10–15» (EV-01)"],
    ["polkaPiece.tools.chosen.bar", "under the header of «Инструменты», «Выбрано: такт 16» (TL-03)"],
]);
/** Texts of the interface before 2.0 that no screen of «Полка» shows yet: each is rewritten with the screen that shows it. */
const NOT_ON_A_SCREEN_YET = new Map([
    ["sources.appWrittenBars.one", "«Как напечатано»: the sources' screen is a later stage"],
    ["sources.appWrittenBars.few", "«Как напечатано»: the sources' screen is a later stage"],
    ["sources.appWrittenBars.many", "«Как напечатано»: the sources' screen is a later stage"],
    ["performance.added", "a version's status: the sources' screen is a later stage"],
    ["drafts.seamTitle", "a draft's seam: drafts are a later stage"],
    ["drafts.toastAnchored", "a draft's toast: drafts are a later stage"],
    ["drafts.toastUnanchored", "a draft's toast: drafts are a later stage"],
    ["drafts.toastResized", "a draft's toast: drafts are a later stage"],
]);
const NUMBERED_BAR = {
    ru: /такт\S*[ :]+\{\d\}|\{\d\} такт|затакт\S* по \{\d\}/i,
    en: /\bbars?:? \{\d\}|\{\d\} bars?\b|pickup to \{\d\}/i,
};

test("no text on the screen writes a bar's number with the word «такт»: only VoiceOver's, the shelf's and the tools' do", () => {
    const worded = [...new Set(texts.filter(([language, , text]) => NUMBERED_BAR[language].test(text)).map(([, key]) => key))];
    const unlisted = worded.filter((key) => !SPOKEN_BARS.has(key) && !ON_THE_SHELF.has(key) && !NOT_ON_A_SCREEN_YET.has(key));
    assert.deepEqual(unlisted, [], "write the bar in numerals (barsSpan: «8.», «5–8»), or list the text as VoiceOver's with where it is said");
    const needless = [...SPOKEN_BARS.keys(), ...ON_THE_SHELF.keys(), ...NOT_ON_A_SCREEN_YET.keys()].filter((key) => !worded.includes(key));
    assert.deepEqual(needless, [], "a listed text that names no bar's number any more leaves the list");
});

test("the place's rows and notices say «+1» and numerals, never «такт до места» or «добавить такт», on the screen", () => {
    const shown = new Map(texts.filter(([language]) => language === "ru").map(([, key, text]) => [key, text]));
    assert.equal(shown.get("polkaPiece.leadBar"), "+1 перед местом");
    assert.equal(shown.get("polkaPiece.leadBar.mark"), "+1 перед местом");
    assert.equal(shown.get("polkaPiece.addBar"), "+1 после места");
    for (const key of ["polkaPiece.added", "polkaPiece.removeBar", "polkaPiece.newPlace", "polkaPiece.cleared", "polkaPiece.addBar.becomes"]) {
        assert.doesNotMatch(shown.get(key), /такт/i, `${key} is on the screen`);
    }
});

/**
 * music-core's own texts that a screen of «Полка» writes as they are (the stage 3 panels; review of #1084: the words
 * above are not all the screen shows): by call, each field shown, as music-core answers it in the contract fixtures
 * (tests/contracts/facade-answers, in English). Where such a text names a bar, music-core answers it in numerals with
 * the same in words beside it for VoiceOver (its `BarText`): `fingering.suggest` "summarySpoken" and facts[].spoken,
 * `rhythm.place` syncopations[].spoken. A field the iPad writes in numerals itself and gives VoiceOver alone is not
 * here: `rhythm.place` patterns[].label (PolkaRhythmFacts writes `barsList` of its bars) and `understand`
 * signs[].where (VoiceOver alone reads it, PolkaSignRow.said). The example has no syncopation and no recognised note
 * to check: a syncopation's label is held by music-core's PlaceRhythmTests, a hint's doubt (B-09) by NoteDoubtTests and
 * NoteDoubtFacadeTests.
 */
const CORE_SHOWN = {
    "fingering.suggest": ["basis", "strategies[].summary", "strategies[].facts[].text", "strategies[].facts[].places[].label"],
    "rhythm.place": ["patterns[].figure", "syncopations[].label"],
    understand: ["signs[].text", "tryFirst[].doubt"],
};
/** The hints of `understand` tryFirst[] whose text the hidden notes' shelf writes (`PolkaHiddenNotes.offered`): not the line's. */
const HINTS_SHOWN = ["tryFirst.firstNotes", "tryFirst.key", "tryFirst.chords"];
/** The words beside them, for VoiceOver: each names its bars by the word, so a screen reader never says «6.2» as a fraction. */
const CORE_SPOKEN = { "fingering.suggest": ["strategies[].summarySpoken", "strategies[].facts[].spoken"] };
const CORE_NUMBERED_BAR = /\bbars? \d|такт\S* \d|т\. \d/i;

/** Every string at `path` ("a[].b") of `value`. */
function fieldTexts(value, path) {
    return path.split(".").reduce((found, step) => found.flatMap((each) => {
        const next = each?.[step.replace("[]", "")];
        return step.endsWith("[]") ? next ?? [] : [next];
    }), [value]).filter((text) => typeof text === "string");
}

test("no text of music-core's that a «Полка» screen writes names a bar by the word; VoiceOver's beside it does", () => {
    const fixtures = new URL("../contracts/facade-answers/", import.meta.url);
    const answers = readdirSync(fixtures).filter((file) => file.endsWith(".json")).flatMap((file) => read(new URL(file, fixtures)).answers ?? []);
    const worded = new Set();
    for (const [call, paths] of Object.entries(CORE_SHOWN)) {
        const answered = answers.filter((answer) => answer.call === call).map((answer) => answer.answer);
        assert.ok(answered.length > 0, `${call}: no answer in the fixtures`);
        for (const path of paths) {
            if (answered.flatMap((answer) => fieldTexts(answer, path)).some((text) => CORE_NUMBERED_BAR.test(text))) {
                worded.add(`${call} ${path}`);
            }
        }
    }
    const hints = answers.filter((answer) => answer.call === "understand").flatMap((answer) => answer.answer.tryFirst ?? []);
    for (const id of HINTS_SHOWN) {
        const said = hints.filter((hint) => hint.id === id).map((hint) => hint.text);
        assert.ok(said.length > 0, `understand ${id}: not answered`);
        if (said.some((text) => CORE_NUMBERED_BAR.test(text))) {
            worded.add(`understand ${id}`);
        }
    }
    assert.deepEqual([...worded], [], "the screen writes numerals, VoiceOver the words: answer both (music-core's BarText), or write the numerals on the iPad (barsSpan)");
    for (const [call, paths] of Object.entries(CORE_SPOKEN)) {
        const answered = answers.filter((answer) => answer.call === call).map((answer) => answer.answer);
        for (const path of paths) {
            const spoken = answered.flatMap((answer) => fieldTexts(answer, path));
            assert.ok(spoken.length > 0, `${call} ${path}: not answered`);
            assert.ok(spoken.some((text) => CORE_NUMBERED_BAR.test(text)), `${call} ${path}: VoiceOver's text names its bars by the word`);
        }
    }
});

test("the fields read are there: a renamed field does not pass by being empty", () => {
    assert.deepEqual(fieldTexts({ a: [{ b: "x" }, { b: "y" }, {}] }, "a[].b"), ["x", "y"]);
    assert.deepEqual(fieldTexts({ a: "x" }, "b[].c"), []);
    assert.equal(CORE_NUMBERED_BAR.test("3 position shifts (in bars 2–3)."), true);
    assert.equal(CORE_NUMBERED_BAR.test("3 position shifts (in 2–3)."), false);
    assert.equal(CORE_NUMBERED_BAR.test("по аккорду на такт"), false, "the word as a concept stays");
});

/** Swift that writes Russian and is no text of a screen: the language's own data, what the assistant's model reads, the DEBUG samples. */
const RUSSIAN_IN_SWIFT = [
    "Library/LibraryShelf.swift", // the alphabet of the shelf's letters
    "Assistant/Dictation.swift", // the terms speech recognition listens for
    "Assistant/AssistantTurns.swift", "Assistant/AssistantActing.swift", // words to the model, never shown
];

test("no text of a screen stands in the code: it is in a file of each language", () => {
    const written = readdirSync(swiftDir, { recursive: true }).filter((file) => file.endsWith(".swift") && !/PolkaGallery\w*\.swift$|Seed\.swift$/.test(file))
        .filter((file) => (readFileSync(new URL(file, swiftDir), "utf8").replace(/(?<!:)\/\/.*$/gm, "").match(/"(?:[^"\\]|\\.)*"/g) ?? []).some((text) => /[а-яё]/i.test(text)));
    assert.deepEqual(written.sort(), [...RUSSIAN_IN_SWIFT].sort(), "put the text into the folder's Words/*.json and read it by its key");
});
