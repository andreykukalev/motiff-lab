# 0046 · The musician's own chords, key and sections, kept with the piece (project file version 26)

Status: proposed (version 2.0 «Полка», stage 4 «Понять место и пьесу», PR 2: the engine and the file), 2026-12-23.
Built in three pull requests, in this order: the model, the file and its merge (1, 2, 6, 7); the calls and the
assistant's parts (3, 4, 8); the facts (5).
The brief for the implementation, 4.4.6, 4.6.4, 4.7.8, 4.7.14, 4.7.17, 4.12.11, 5.4 and section 5; rules 16 and 19;
canvas O-05 to O-08, B-07, B-18. The screens are the stage's later pull requests.

## Context

The app reads chords, a key and a form from the notes, and is at times wrong or says nothing: in «К Элизе» bar 13
holds only E and B, so no chord is named there. What the musician hears had no place in the piece. The tempo they set
(`Project.PlayerTempo`) and the key signature and meter they say a scanned page prints (`Scan.Marks`, `ReadingMark`)
are kept already.

## Decision

### 1. One reading beside the app's own, never in its place

`Analysis.OwnReading` holds three lists, each in time order, in ticks of the working notes:

- **chords** (`OwnChord`): a place, a root as a letter with at most one sharp or flat, one of the kinds the app itself
  names (`ChordQuality`) and when it was set;
- **keys** (`OwnKey`): the tick it holds from, to the next one, and the key with its mode; a key for the whole piece is
  one from its start and takes the place of every other;
- **sections** (`OwnSection`): a place and a name, if they gave one. Two may bear one name; a section may start inside a
  bar. The app proposes none (brief 4.7.17).

The app's reading is worked out as before and is never written over, so clearing a value gives it back word for word.

### 2. A new place over an old one

Chords do not overlap, nor do sections. Where a new one lies over an old one the old one gives way at the edge: what is
left of it stays, one wholly covered goes, one cut in the middle leaves both ends (`OwnPlaces`, one rule for both).
The answer says which gave way and what is left, and Undo puts it back.

### 3. The same notes elsewhere are an offer

`SameNotes` finds the places as long, at the same point of their bar, that sound exactly the same note names. It is an
answer: a chord is set on another place only when the musician taps it, one or several at once in one step.

### 4. Meter and tempo keep the model they have

Meter is what the musician said of a scan's page or of a recording's bars, tempo is `PlayerTempo`; `ownReading` answers
both beside the rest so a screen has one place to read, and nothing keeps them twice. For a MusicXML or MIDI file there
is no own meter: another meter lays its bars anew and renumbers every bar, which no point of the brief describes (open
question 1).

### 5. Facts stand on them and say so

What is read from chords, a key or sections is read with the musician's where they gave one, and names each support as
data (`FactSupport`: «ваш аккорд, 13.», «ваша тональность», «ваши разделы», «ваш темп») for the screens to draw. A value
the musician gave is a fact: never «похоже», and never doubted for unchecked notes under it.

- An own chord takes the place of the chords found under it (`OwnChords.Over`); a bar's chord is still the one held
  longest in it. An own key holds over the app's key lane from its tick on (`KeyLane`).
- `OwnSupports` lays the supports over facts already made, so no analyser knows whose a value is.
- Stops are read with the musician's chord as the harmony under the note, and in their key; how a phrase ends, in the key
  they named there. A place of a return or a stop no phrase of theirs names is named by their section.
- What is new is counted once for the piece and told by the musician's sections (`SectionNovelty`; the rule since build
  1.38, `structure`): a bar is new when its melody, the highest notes, was heard in no bar before it, note for note or
  moved whole. The sections' counts add up to the piece's: 41 of 106 on «К Элизе» (canvas VP-01, O-06). With a quarter of
  its bars new or fewer a section is told as a repeat of the earlier section it shares the most bars with.

### 6. The file: version 26, `minReader` 25

`workspace.ownReading` is written only while something is set (`project-file.md`, "The musician's reading"). A build
that reads 25 keeps it as an unknown field, shows the piece read-only and never saves it, so nothing is lost: checked
with the music-core of the tag `v1.24` (`Golden/README.md`). The minimum reader is therefore not raised.

### 7. Sync

Entity by entity against the copy both last agreed on (`OwnReadingMerge`): a chord and a section by its place, a key by
its tick. What both said of one place differently, or two sections that would overlap, keeps the copy saved last and is
recorded as a conflict, so the other copy is kept beside: nothing the musician set is lost silently. The same chord set
on both is no conflict.

### 8. The assistant

The chords, the sections and the key go in the musician's layer, as theirs, with nothing but their bars (parts
`chords`, `sections` and `named`). The consent already names the key, the sections and the corrected chords (0045,
section 4), so its version stays. In the app's own facts a chord or a key of theirs is marked so, and a fact standing on
one names it, so the assistant tells it as theirs and not as the app's finding.

## Consequences

- **Nothing leaves the file when other Notes become the working ones** (`FollowedReading`). Each chord, key and section
  remembers where it was set, the Notes and the place in them (`OwnHome`), and is looked for from there each time other
  Notes work: a chord or a section lies over those of its bars the new notes have, a key holds from the first of its
  bars they have, one at the piece's start from the start. What is not found, or finds no room beside the others, waits
  (`OwnReading.Waiting`), read by nothing, and is looked for again with the next notes; with the notes it was set on it
  is back exactly as it was set. A bar is there only when its music is (`ReadingMatch.Music`: more than half its onsets at
  the same place, or three quarters of them anywhere in it; a silent bar only as a silent one), so nothing lies over
  music it was not said of. The toast counts those that began or ended in a bar that is not there and those that now wait.
- A chord or a section changed in the other notes is one set there from then on. Deleting Notes takes what waits with
  them, as it takes their motifs; what of it was found stays where it lies.
- Two devices with different working notes: the other copy's reading is placed in the notes of the copy saved last by
  the same rule before the two are merged. What waits with Notes one of them deleted goes with them, unless it was set
  since: then those Notes stay, or the other copy is kept beside.
- In another key («Другая тональность») chords and keys are shown moved and kept as the piece has them.
- Nothing of it goes to analytics.

## Open questions for Andrei

1. An own meter for a MusicXML or MIDI file: not built; recommended to leave until a musician needs it.
2. Chords beyond the ten kinds the app names (sus2, 6, add9) and a bass of its own (C/G): not offered; recommended to
   add them together with the app reading them.
