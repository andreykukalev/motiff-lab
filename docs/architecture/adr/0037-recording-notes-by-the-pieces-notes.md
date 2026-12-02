# 0037 · A recording's notes written by the piece's Notes

Status: accepted, 2026-12-01. Andrei decided the approach on 2026-12-01 (17:40 and 17:45 UTC, thread «Улучшить ноты по записи»: «да, на все твои рекомендации», «буквально то, что я ожидаю» on the prototype), version plan `product/versions/v1.8-plan.md` (the concept «Концепция: запись по нотам пьесы» and «Уточнение 2026-12-01»). Amends [0016](0016-bars-for-transcribed-notes.md) and section 6 of [0022](0022-score-and-performance.md).

Sources (project folder): the research `product/research/score-informed-transcription-2026-11-20/report.md`, the prototype on Andrei's Santiago recording `product/research/recording-notes-2026-12-01/prototype/` and the measure `product/research/recording-notes-2026-12-01/measure.md` (v1.8 з-1: the repository's reference recordings and the ratchet `tests/backend/Unit/MotiffLab.MusicCore.Tests/Import/Transcription/Golden/recording-measures.txt`).

## Context

0016 works out a recording's bars, tempo and key from the playing alone. The engine hears the notes almost cleanly; what goes wrong is the structure. On Santiago the app writes 157 bars where the print has 55 and a pickup, the quarter twice as fast as played and 18 of 55 downbeats of the print on a bar line, and from that come the fractional values, the rests and the ties of «страшные» notes. The hint the iPad sends from the working Notes (their metre and tempo, since v1.1) changes nothing on the four recordings measured: the tempo hint is used only when the bass keeps no beat, and a metre the playing supports less well is refused. 0022 section 6 promised that a score helps its recording; it was not built. Laying the print's bars and beats as played on the same notes (the prototype) gives 56 bars, every downbeat on a bar line, and notes Andrei called what he expects.

## Decision

### 1. Three cases, one order of sources
- **The player entered nothing** and the piece has no Notes: the bars are guessed as 0016 does, plus the reading rules of the v1.8 plan. The result is honestly worse.
- **The player entered the recording's metre, tempo or pickup** (in «Распознать», or later in the notes' ⓘ): they come first. The metre and the pickup are taken as given; the tempo is a hint the beat search follows on every path, the bass's included.
- **The piece has working Notes:** the frame comes from them (section 2). Where the player's entries and the Notes differ (metre, pickup, tempo), the player's entries win. Where anchors exist the beat follows the playing (a flat tempo there made Andrei's prototype «дикий»); the entered tempo is used for every stretch without anchors (Before, Between, Outside, After) instead of borrowing the neighbours' beat, and the entered meter and pickup lay the bars as now (lead's decision, review of v1.8 з-3).

Priority, always: what the player entered → the piece's working Notes → guessing (0016).

### 2. From the Notes, the structure; never the notes
The recording's notes are aligned with the Notes (0022's alignment: groups of simultaneous notes, with gaps), giving anchors «this beat of the Notes sounds at this second». From the anchors and the Notes come: a beat map that follows the playing between anchors, the bars and their numbers, the pickup, the metre changes, the key signatures and the spelling. Every property taken from the Notes is marked inferred, with the Notes it came from.

What is never taken: the notes heard keep their pitch, their time and their sound; no note of the print is added; a rhythm the performer clearly plays differently from the print is written as played (a dotted pair played even stays even). Moving each note onto its printed place (approach A3 of the plan) is not done.

### 3. Where the playing leaves the Notes
- A stretch longer than two bars without anchors (a free intro, a cadenza, improvisation) is «вне опоры»: it keeps its own 0016 grid, and ⓘ says so.
- Bars the performer inserts are numbered after the bar before them: «12а», «12б»; the other bars keep the print's numbers. Skipped bars and repeats are gaps of the alignment.
- When fewer than half of the notes match, the Notes are not applied and the player sees why: «Совпало 18 % нот — ноты записаны по записи».
- A recording in another key is found by trying the 12 transpositions; the app says «запись на полтона выше нот» and transposes nothing silently.

### 4. Kept, not recomputed
The anchors are kept with the recording's notes, as 0016's grid and 0022's anchors are: a better algorithm later does not move notes already written. Removing the reference Notes leaves the recording's notes as they are, marked «опора удалена». How they are saved is project file format 20 (v1.8 item з-5); until then the frame lives in memory only.

### 5. Measured
Every change to how a recording's notes are written is judged by the measures of the v1.8 plan on the reference recordings, a ratchet that can only get better, and by hand on Andrei's recordings: the print's downbeats on bar lines, bars and pickup as printed, no tempo doubled or halved, notes at their bar and beat, readability against the print, and the guards: no pitch changed, no note added, every deliberate deviation written as played.

### 6. The reading rules (v1.8 з-3а)
In all three cases, for a recording's own notes written «Для чтения» only: the piece's notes heard, and another version written above them (with that version's own pedal, through its anchors). The sound, the notes' times and «Как сыграно» do not change, and nothing else takes them: not Notes from MusicXML, PDF or MIDI, and not a variation of heard notes, in place or as an ossia, which is written as before (lead's decision, review of з-3а).
- **The pedal holds a note.** A chord whose keys are let go while the sustain pedal is down is written on until the pedal comes up (the last chord on a staff too, never past the last bar), as playback holds it (0016 item 10, `PlaybackPedal.Release`), and to the next onset on its staff when the pedal comes up less than a quarter before it, instead of a short value and a rest. The pedal is still not marked «Для чтения».
- **Common syncopations take one value**, notes only, never rests (Elaine Gould, «Behind Bars», chapter «Meter», on syncopation: the beat and the half-bar of 4/4 stay visible except in these patterns). The patterns are relative to the beat of the signature, named here for a quarter beat: in simple meters 16th–8th–16th, 16th–dotted 8th, 8th–quarter–8th and 8th–dotted quarter, so in 2/2 the 8th–quarter–8th is a quarter–half–quarter at the half-note level, and 3/8 counts its eighth as the beat; in compound meters only the 8th–quarter inside a dotted-quarter pulse. The middle of a 4/4 or 12/8 bar still holds.

On Santiago with the frame of section 2 (з-3 a1): 3 rests and 156 tied notes, against 138 and 181 without the rules and 26 and 151 in the print (the prototype: 3 and 148).

### 7. The Notes' rhythm and grey notes (v1.8 з-4)
For a recording's own notes written «Для чтения» on a frame from the Notes; the sound, the notes' times and «Как сыграно» do not change, and no note is added or removed.
- **Each bar's rhythm.** A bar written from the Notes has their rhythm: where the Notes' notes start within a beat of the signature, the beat's start always among them, one set for every beat of the bar (16ths, triplet eighths or sixteenths, a dotted pair; a figure the bar repeats is the same set). An onset heard within an eighth of a beat of a place is written there; further from all of them, the performer played it clearly otherwise and it is written as before (0016's grid, the triplets found from the playing). A dotted pair played even stays even (½ of a beat is ¼ from the dotted place). A beat written on a triplet place of the Notes is written as their triplet; places the generator cannot write (quintuplets, triplets in compound metres) are not used. Bars «вне опоры», inserted bars and bars laid by the player's metre have no rhythm. Only the writing changes, as with 0016's grid (`BeatPlaces`, `GridReference.Places`).
- **Grey notes.** A note heard in an anchored group where the Notes have no such pitch, and which the comparison's rule calls a likely hearing error (quiet, or an octave, twelfth or two octaves over a louder note within 60 ms; `PerformanceComparison.IsLikelyArtefact`, the same rule), is grey: written as any note, never removed, in the muted colour the app already has, and counted in ⓘ: «Вероятных призвуков: N (серые)» / «Likely overtones: N (grey)».
- **Not in з-4.** Hands from the Notes (a matched note on its staff in the print): measured, they put the notes on the print's staves but add rests and ties wherever the printed hand holds a note longer than it was played (Amazing Grace overPrint 0.62 → 0.79, All my joy tied notes 37 → 52), so they are a later item (lead's decision, review of з-4). Ornaments: short notes heard before a note the Notes ornament stay as played (grace notes only as 0016 writes them); writing them as the Notes' ornaments is a later item. The seams of the reference in «Проверить» («Шов опоры: с такта N такты по записи», «… снова по нотам», «Переход в нотах: такт 23 → 10») need a new Check reason, which the project file stores by name: a saved-format change, so they go with format 20 (з-5).
- **Measured.** Line `a2` of the ratchet, no worse than `a1` on any measure. Tuplets and 32nds are judged by their distance from the print's count, not as fewer is better: the Notes' triplets and 32nds written as printed are the point (lead's decision, review of з-4). A frame after free playing writes the Notes' pickup as a short bar «0» after the bars «вне опоры»; the measure reads the pickup from that bar (Für Elise).

## Consequences
- 0016 stands for the first case and for stretches «вне опоры»; its grid, which holds one metre, gets a frame that can carry the Notes' metre changes and bar numbers.
- 0022 section 6 is built for recordings: the Notes help their recording. The other direction (a recording catching the Notes' misreadings) stays as 0022 says.
- Nothing new leaves the device: the Notes are used on the iPad; only the sound goes to the scan server, as before.
- «Слушать с подсказкой» (the engine hearing the recording with the Notes, approach Б) is not part of this; it would send notes to the server.
