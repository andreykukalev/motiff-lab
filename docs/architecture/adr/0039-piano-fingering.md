# 0039 · Piano fingering: a view worked out per request, inferred throughout, one path with the guitar

Status: proposed (version 1.10, item fingering-core), 2026-12-04. Andrei's go of 2026-12-04 00:50 UTC on the 1.10 plan
(«На все вопросы да»; scope «а»: both hands, single notes and chords up to five per hand). Spec: product `specs/fingering.md`.

## Decision

1. **A view, never saved.** `fingering.suggest` works the fingers out from the passage's notes each time (module
   `Fingers`, `FingeringSuggestion.Of`). Nothing is stored until the player keeps it as their own fingering with
   `fingering.set`'s "fingers" (the existing `Marks.Fingering`, one change, one undo). Project file stays 21.
2. **Inferred throughout.** Every suggested finger is `inferred` with a confidence (0.8 where all strategies agree, 0.6
   where they differ, at most 0.5 where the note's hand was inferred); the player's own are `userEdited`. A note without a
   hand takes the one its staff shows over the whole piece (`Events.StaffHands`, the one rule the score's staves use: a
   track on two staves split at middle C, a track on one staff by its clef), and the answer says so. Notes never change.
3. **The model.** Per hand, the notes struck together (within 30 ticks) are a group; a single note may take any finger, a
   chord takes fingers in the order of its keys from the thumb's side (right hand's thumb lowest, left hand's highest);
   more than five keys leave the inner ones unfingered, a finger the player gave such an inner note dropped with it (the
   note stays unfingered; lead, 2026-12-04). The player's fingers are fixed. Spans per finger pair after
   Parncutt, Sloboda, Clarke, Raekallio, Desain (1997), table 1, scaled by hand size (large as published, medium 0.9,
   small 0.8 of the comfortable and practical widths). A finger holding a sounding key is busy.
4. **Named rules** (`FingerRule`): stretch beyond comfortable, spread beyond relaxed, cramped, position shift (next key out
   of practical reach), thumb-under and crossing over the thumb (cheaper with the thumb on white and the finger on black,
   dearer under the second finger and a little under the fourth), a wide passing (wider than comfortable, alike in every
   strategy, up to two semitones beyond practical; wider, the hand shifts), crossing of other fingers, weak finger 4 on a white key, 3-4-5 runs, thumb or 5 on a
   black key beside white ones, the same finger on another key, a key struck again with the same finger at a fast tempo
   (< 0.18 s; fast repeats change fingers, 3-2-1; slow ones may keep one), a busy finger, consistency (a pitch class taking another finger than the last time), and
   the stable thumb (on a white-key tonic, the thumb on a white key other than the tonic, subdominant or dominant: the
   methods turn the hand on the primary degrees; the tonic is the piece's opening key, moved with "semitones").
5. **Strategies are weight sets** (`FingerWeights`): «fewerShifts» (stretch cheap, shifts and passings dear),
   «positions» (stretch dear, shifts cheap), «phrases» (as fewerShifts, but a shift, passing or same finger costs a tenth
   at a phrase start or after a 16th's rest). A strategy whose fingers equal an earlier one's is answered once ("same").
   A passage's ends are scored as they are (no virtual neighbour continuing the run): the methods start the left hand on
   5 and end the right on 5 because the run stops there; a virtual neighbour, measured, broke most of the scales.
6. **One path.** The cheapest path over groups (Viterbi with a carried value) is `Fingers.CheapestPath`, moved out of
   `Guitar.Fretboard.Lay`; both engines use it; the guitar's answers are unchanged. `Fingers` is layer 7, under `Guitar`.
   The piano keeps the two cheapest ways to reach each way (`keep`), for what a key costs depends on the fingers the notes
   took before (consistency): a run dearer at its start and cheaper later (3-4 in F sharp minor) is not lost. The guitar
   keeps one.
7. **Facts** (`fingering.passings`, `.shifts`, `.stretch`, `.awkward`, `.own`) and the trade-off line state only what the
   chosen path paid, in Russian and English.
8. **Notation.** `notation` writes `<fing>` for the player's fingers and, with "suggestedFingers", the shown suggestion
   with `type="suggested"` (Verovio adds it to the SVG class: plum on the page), over the right hand's staff and under
   the left's. In another key ("semitones" ≠ 0) the player's own fingers are left out, from the notation and as the
   suggestion's constraints: they were given for the written key (plan decision 5); "fixed" fingers sent with the request
   still hold, and a suggestion shown is for the notes moved and is written.
9. **Drafts.** In 1.10 a draft shows a suggestion only, with no «Оставить»: a draft keeps no marks without a project
   format change (lead, 2026-12-04).

## Note of 22 December 2026 (version 2.0, stage 3 «Помощь в чтении и пальцы»)

Decision 8 is replaced for the piano: the digits are no longer part of the notation. `notation` writes no `<fing>` for
the musician's own fingers and ignores "suggestedFingers"; the page draws both as a layer over the engraved notes
(`Scripts/score/head-marks.ts`, `ipad-page/page-head-marks.ts`), placed from the score's geometry it already read, so
a finger set, taken away, pinned or suggested never engraves the notes again and the main thread only draws
(`docs/performance.md`; the stage 3 plan's risk «цифры пальцев слоем»). The musician's own digits are drawn in their
hand (`hand-mark`, `pencil`), the app's printed in its frame (`app-label`, `app`): anything inferred stays marked as
such. A suggested digit is written only at the way's points (`fingers[].key`: where a hand starts, shifts, passes the
thumb, crosses over or stretches; brief 4.10.22), never over one of the musician's own, which the suggestion keeps as
fixed conditions as before (decision 4). The way «phrases» is worked out only where the musician has marked phrases
of their own ("ownPhrases"). The saved data is unchanged: the marks' "fingering" and the project file's version. A
guitar version's left-hand fingers are still the notation's (0038 section 9). In another key the musician's own digits
are not drawn, as before.

## Later

Keeping fingers in a draft (a format change); tempo and articulation beyond repeated keys; hand anatomy (finger lengths); glissando, crossed hands and redistributing
notes between hands; handwritten digits; fingers in the roll; several guitar strategies.

## Consequences

Quality measured in the item note (scales, arpeggios, Für Elise timing); the rules' weights are a ratchet in
`FingeringQualityTests`.
