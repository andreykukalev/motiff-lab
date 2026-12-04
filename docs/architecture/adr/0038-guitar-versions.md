# 0038 · Guitar versions: a view worked out from the piece's notes, three levels, inferred throughout

Status: accepted, 2026-12-02. Andrei: «Давай реализовывать. Добавим гитары. Мне это сейчас нужно.» (22:32 UTC); his
answers of 22:37 UTC: a steel-string acoustic in standard tuning, six strings, about 20 frets in reach; format 21 for
the later guitar draft. Built in version 1.9 «Гитара», item я-1 (music-core); the iPad's screen is item и-1, the draft я-2.

Sources (project folder): the version plan `product/versions/v1.9-plan.md` and the prototype the plan measured (its rules
and its numbers on Für Elise; the player's own pieces stay out of the repository, their counts only).

## Context

Players who also play the guitar want the piece they read at the piano as something to play on the guitar: the tune with
a bass, or the tune with chords over it, laid on the fretboard so the hand can reach it. A prototype outside the app did
this for three pieces and showed what works: the top voice as the melody, an octave that puts it in the guitar's middle,
one bass note a chord, the harmony read by a finder, open shapes with a capo, and a fingering found as a path rather than
note by note. It also showed where it fails: where the top voice of the right hand is an accompaniment's broken chords,
the melody is inside, and no rule finds it for sure.

## Decision

### 1. A view, not a copy

A guitar version is worked out from the piece's working Notes each time it is asked for (`Guitar.GuitarVersion.Of`), and
nothing of it is saved: no project-file field, the format stays 20. The same notes, meter, key and request give the same
version (pure, deterministic, integer costs). The player's own guitar version, kept and edited, is a draft with project
file 21 (item я-2, section 8).

### 2. The instrument

`GuitarInstrument` is data: the open strings' pitches from string 1 (E4 64, B3 59, G3 55, D3 50, A2 45, E2 40) and the
frets (20). A capo raises every open string; frets are counted from it. Only standard tuning is offered now; another
tuning is another `GuitarInstrument`, not new code.

### 3. Three levels

- «Мелодия» (free): the melody alone. The melody is the top voice (`MotifTexture`, the right hand's highest note at each
  onset), each note held at most to the next, moved by the octave that puts most of it between G3 and F5, and each note
  still outside E3–A5 by an octave of its own (said: "folded").
- «Мелодия и бас» (Pro): the melody over one bass note for each chord in each bar: the lowest note not in the melody
  struck in the chord's first beat, held to the chord's end in the bar, in the octave from the guitar's lowest note up and
  under the melody. Where the hand cannot hold it with the melody, it is played an octave up, let go early or left out,
  each counted and said.
- «Мелодия и аккорды» (Pro): the melody with chord names over it: the harmony finder's chords (`HarmonyAnalyzer`) at a
  lead sheet's pace, one a half bar in 4/4, 2/2 and 6/8 and one a bar otherwise; a seventh carried only by short passing
  or neighbour notes is named as its triad. Each chord has a shape for the legend, an open one where there is, else a
  movable barre on the 6th or 5th string; with no capo asked for, the capo (0–7) is chosen where most chords are easy open
  shapes, less a little for each fret.

### 4. The fretboard

The notes struck together, with what is still held and the bass's choices, are laid on the fretboard by a Viterbi path over
the positions each could take (`Fretboard.Lay`): every note on its own string, at most four fretted within a stretch of
four frets, the melody on the highest string sounding, a held note kept where it is and paid for once, where it is
struck; a bass is let go early only where the hand cannot hold it with what is played. The hand is placed by its fretted
notes only (the frets its first finger can rest on and reach them all); open strings never move it (it stays where it last
was), and it moves only by the frets it must. Two strategies weigh the path: «Удобно» (few shifts, open strings where they help, the hand in the
first positions, its first finger at the 4th fret or lower, unless the music asks for more) and «Внизу грифа» (as near
the nut as the notes allow; Pro). For each note the answer gives the other places it could take at that moment, for the
tap popover.

### 5. Everything is inferred, and said

The melody of a piece with chords, the bass, the chords and every position are the engine's: marked inferred. The melody
of a piece that is one line is the piece's own. Where the top voice moves through the chord's notes for three bars or
more, the melody there is marked less sure (0.5) and a fact says the melody may lie inside. The facts (`guitar.*`, in
Russian and English) say only what the version did: the octave, the folded notes, the bass moved, the chords and the
seventh left out, the capo and why, the highest fret and where, the bars hard for the hand.

### 6. The notation

The version is written as MEI that the bundled Verovio 6.3 engraves: a staff in the treble clef with an 8 below (the
notes at their sounding pitch, shown an octave up) and/or tablature (`tabGrp` notes with `tab.course` and `tab.fret`; a group's id is `tab-c_` and its first note's, a note's `tab-` and its own),
chord names as `harm type="inferred"`. With both, the tablature draws no note values (the staff above gives the rhythm);
alone, it draws them (`tabDurSym`). A note's id is the piece's on the staff and takes `tab-` in the tablature.

### 7. Pro and the app

Music-core works out every level for anyone who asks; which levels, capos and strategies the player may ask for is the
app's to check against the account's plan (0025: on the device = free; the guitar's higher levels are Pro by product
decision). The facade's call is `guitar.view` (contract 17, a call added).

### 8. The guitar draft (project file 21, item я-2)

«Сохранить для гитары» keeps the version the player likes as a draft (0034) of the whole piece, which the player then
works on: `Projects.Drafts.GuitarDraft`, the draft's `DraftGuitar` (Andrei's answer 2 of the plan, 2026-12-02 22:37 UTC:
format 21).

- **What it keeps.** The instrument (the open strings and the frets), the capo and whether the engine chose it, the
  level and the fingering asked for, and each note's string and fret as the engine chose them when the draft was made.
  Its notes are an ordinary draft place whose base is a copy of the Notes it was saved from, with their provenance and
  their original's fingerprint, so the draft stays whole when the Notes change or go.
- **What it works out.** The version is worked out again from the draft's notes each time, with the capo kept, and each
  note is laid where the draft keeps it (`GuitarVersion.Placed`): the draft's places win over the engine's, so a later
  engine never moves a note the player kept; a place that no longer sounds the note falls back to the engine's. The
  other places a note could take are found again with the notes sounding with it as they are now, and so are the
  highest fret and the bars hard for the hand. Everything stays inferred.
- **«Другая струна».** The player puts one note on another string as a step of the draft's journal (`DraftString`,
  `kind` `string`), only at a place the version lists for it (playable with the notes sounding with it); any other is
  refused and the draft does not change. The step is the player's (no `origin`); its note answers `chosen`, and a fact
  (`guitar.chosen`) says how many notes are on the string the player chose and in which bars, nothing more. It is undone
  as every draft step is, by `drafts.undo`; drafts have no redo, and neither has the guitar draft (the lead, 2026-12-03).
- **Sync.** Drafts merge by id (0034); a guitar draft both copies changed by «другая струна» alone, on other notes,
  keeps both journals' steps where each stays playable with the other's; any other change on both sides is the usual
  draft conflict (`SourcesMerge`, `MergeCheck`).
- **Older builds.** `minReader` stays 18: 1.6 to 1.8 open a file of version 21 read-only, keeping `guitar` as an
  unknown field of the draft and a draft with a `string` step as an unknown one, so they show such a project and change
  nothing of it.
- **The facade** (contract 17, calls added): `drafts.newGuitar` (from the request `guitar.view` was asked with),
  `drafts.guitar` (the draft's version as `guitar.view` answers a piece, with "chosen") and `drafts.guitarString`; the
  draft list's entry says "guitar" {level, strategy, capo} for the Sources mark and the library. Which players may save
  and change a guitar draft (Pro) is the app's to check.

### 9. The left hand's fingers (version 1.10, item guitar-fingers-core)

Andrei's answer 3 of the 1.10 plan (2026-12-04 00:50 UTC): the guitar shows left-hand fingers, under the guitar's Pro
rules (free at «Мелодия»). They are derived from the places the engine laid (or a guitar draft keeps), never searched
again and never saved (`Guitar.GuitarFingering`): at each onset the hand may rest where its first finger reaches every
fretted note sounding (`Fretboard.HandOf`); its position (the first finger's fret) stays while the onsets allow it, open
strings never move it, and at the first fretted note and wherever it must move the first finger goes to the lowest fret
the hand then plays (the highest fret all the onsets up to the next move allow); where it must move while notes struck
earlier are held, it moves where they were struck, when one position from there reaches. At every onset the frets
sounding, held and struck, take fingers in their order (a higher fret a higher finger, one fret one finger: a barre),
each nearest its own: a struck note's is its fret less the position and one (the fourth beyond the four frets, a
stretch), a held note's the one it has, changed only where the order leaves no other way and then as little as it can,
still in order with every note it sounded with (review of the item, 2026-12-04). An open string is 0.
`guitar.view` and `drafts.guitar` answer each note's "finger"; with "fingers" the notation writes them as the app's
(`<fing type="suggested">`, over the melody and under the bass: on the staff every note's, an open string's 0 too, as the
spec writes it (the lead, 2026-12-04); in the tablature by its `tab-` id, a fretted note's only, the 0 there being the fret) and the facts add `guitar.positions` (the position changes by bar, the frets of the first finger).
One fingering follows the layout chosen («Удобно» or «Внизу грифа»); several fingering strategies for the guitar are later.

## Consequences

- `guitar.view` saves nothing; project file 21 carries the player's own guitar draft (section 8).
- The harmony finder's readings show on the guitar's lead sheet as they are, odd ones too (an augmented or a sharp-spelled
  chord in Für Elise's episode); the chord's confidence and uncertainty are answered beside it.
- Where the top voice is an accompaniment's figure, the melody may be wrong: said, not hidden.
- `Guitar` sits above `Notation` in music-core's layers (it writes through it): layer 8, changed on its own (PR #911).
