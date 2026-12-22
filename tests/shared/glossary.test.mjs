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
        [/piano-roll|pianoroll/i, "piano roll"],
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
    ["roll.js.rollAria", "the archived web's roll; the iPad says roll.ipad.rollAria instead (RollController.labels)"],
    ["polkaPiece.metronome.what", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.silence.note", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.clickBars", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.clickBars.unit.one", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.clickBars.unit.few", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
    ["polkaPiece.metronome.clickBars.unit.many", "the metronome's own sound, not a mouse's word: the canvas's words (B-44)"],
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
const namesMotiffServer = (text) => /сервер\S*\s+Motiff Lab|Motiff Lab(?:'s)? server/i.test(text);

test("only the saving and assistant texts name Motiff Lab's server; scanning says the scan server", () => {
    const named = texts.filter(([, , text]) => namesMotiffServer(text)).map(([language, key]) => `${language} ${key}`);
    const expected = [...MOTIFF_SERVER_TEXTS].flatMap((key) => ["en", "ru"].map((language) => `${language} ${key}`));
    assert.deepEqual(named.sort(), expected.sort(), "«сервер распознавания Motiff Lab» / \"Motiff Lab's scan server\" where a file is read");
});
