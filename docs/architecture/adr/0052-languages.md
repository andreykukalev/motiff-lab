# 0052 · Ten languages, each text in a file

Status: accepted, 2027-01-01: Andrei asked for the languages on 2026-12-31 and to start on 2027-01-01; the designer's rules
are part 13 of «Поведение» and the screens LNG-01 to LNG-06. Built in parts: section 5 says what is there.

## Context

The app speaks Russian and English. Belarusian, Ukrainian, Lithuanian, Italian, French, Spanish, German and Polish are to
follow. The interface's texts were already in files, one a language. music-core's sentences were not: about 1,400 pairs of
an English and a Russian text in the code, with the numbers, cases and plurals of both built beside them. Ten languages
cannot be written so, and a translator cannot work in C#.

## Decision

### 1. One file an area and language

- The interface: `<Folder>/Words/<Folder>.<language>.json`, a screen of the workspace its own pair, and `src/shared/wwwroot/i18n`.
- music-core: `src/backend/MotiffLab.MusicCore/Text/<area>.<language>.json`, an area a namespace, in the assembly.

Both are flat: a key and its text. The files travel with the app and change with a build, so the app needs no network
and a text has the history of the repository. No text is fetched, and none is left in the code.

### 2. ICU MessageFormat, the part the sentences need

music-core says a sentence by `words.Say("analysis.harmony.chords", ("count", chords.Count))`. The text names its values:
`{count} {count, plural, one {аккорд} few {аккорда} many {аккордов}}`, `{up, select, yes {выше} other {ниже}}`. Each
language orders the values, and bends its words, as it needs, and may leave out a value another needs. `Message` reads
only values, `plural` and `select`; `PluralRules` has the rules of the Unicode CLDR. No package: the ones for .NET format
by reflection or carry the whole standard, and the core compiles ahead of time for the iPad.

A sentence is translated whole. Code never joins words of a language, and a noun that needs another case in some
language gets a text of its own («малая терция», «на малую терцию»).

The app's name is a value too: every text says `{app}`. music-core has the name in `AppIdentity`, the iPad app in
`Config/Base.xcconfig`, and a test keeps the two the same.

### 3. What is translated

The interface, music-core's sentences and the assistant's answers. What the musician wrote (notes, names, observations,
questions) stays as written, and so do titles, composers, chords and the signs of notation. A name the app gives is worded when
it is shown; where a file has to keep it, the file keeps a mark beside it. The terms of music and of the
app have one translation each, in the [glossary](../../languages/glossary.md).

### 4. Which languages are offered

Only one whose texts are all there. A language the iPad asks for and the app does not have becomes English. The texts
of the eight new languages are translated by AI, and the app says so; Andrei reads the Belarusian and the Ukrainian ones.

### 5. Checks

`MessagesTests`: every language has the same keys, the code says each of them and no other, a text reads only the values its
sentence gives, and a plural has every form of its language. Words of a language stand in the code only where it reads what
a musician, a file or an answer says; the test names those files. `tests/shared/i18n.test.mjs` does the same for the interface.

## Consequences

- A new language is files, its plural rule and its place in the list; no sentence is touched.
- A sentence is read in two places: its key in the code says roughly what the English text says.
- The engine's texts add about 0.2 MB a language. A file is read when its first sentence is said.
