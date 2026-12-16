# Code map: iPad `Reference/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Reference`.

## Files

`Reference`, `ReferenceChordsScales`, `ReferenceExplorer`, `ReferenceLookup`, `ReferenceNotation`, `ReferenceOpening`
(`.swift`). The 2.0 cutover deleted the views (`ReferenceCard`, `ReferenceExplorerView`, `ReferenceNotationView`,
`ReferenceSheet`, `ChordGlance`); what is said of them below is history.

## The contract others may rely on

- `ChordGlance(chord:text:)`: the app's one small chord card (Andrei, 2026-12-09): symbol, name, step and role
  in the key, notes, keyboard, heard together or broken, from `reference.chord`; the Assistant's answers show it, and
  Insights and the piece map are to show the same card where they name a chord. The Workspace gives it to the answers through the environment (Platform's `ChordCard`, `chordCard`); the piece map's harmony scheme shows it for a chord chosen there (v1.19, `DnaSchemeCards`).
- `ReferenceSheet(start:)` with a `ReferenceStart` (Platform) (`keys`, `key`, `chord`, `chordType`, `scale`, `explorer`) opens the
  Reference at that place (`ReferenceController.open`); nil opens it on the piece's key as before.

## The state it owns

Not recorded yet.

## Baseline entries that protect it

UX baseline: not recorded yet. Quality ratchet: none.
