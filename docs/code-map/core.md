# Code map: music-core (`src/backend/MotiffLab.MusicCore`, `src/ipad/Core`)

Notes, time, analysis, variations and the project file: pure, deterministic, no UI, I/O, cloud or AI. The iPad reads it
through the facade; the API references it.

## Folders (`MotiffLab.MusicCore.<Folder>`, some with sub-namespaces)

- `Words` (`Words.cs`, `Words.Music.cs`): the language and the shared words of every sentence. `Analysis/BarText`: how a sentence a 2.0 screen shows writes a bar (kit «Такты числами»): numerals for the screen («8.», «5–8», «0.3–4», «6.2»), `Words`' words for a screen reader; a sentence is built once with each (`FingeringSuggestion.Summary` and `.Facts` with `PlacedFact.Spoken`, `MotifAnalyzer.SyncopationPlaces` for `PlaceRhythm`) and answered as the text and its "spoken". The iPad's own texts: `BarBeat.swift`, the same rule. Every other sentence (understand's facts, dna, drafts, the guitar's facts, the assistant) still names bars by `Words.Bars`.
- `Time`: `Tick`, `TickSpan` (480 a quarter), `QuarterFraction`, `CanonicalTime`, `MidiTimeBase`, `MusicXmlDivisions`, `NoteValue` (named values, dots), `Anchor` (a score tick sounding at a time of a recording: the alignment's, a performance's and a recording frame's, v1.8 з-3);
  the tempo model (`PlaybackTempo`, `TempoSource`, `TempoBeat`).
- `Events`: `Note`, `Pitch`, `Hand`, `StaffHands` (the hand a note's staff shows, one rule for the staves and the fingering), `KeyMode`, `Provenance`, `Attribution`, the player's corrections (`NoteEditLog`);
  pitch spelling (`NoteNaming`, `NoteNames`, `PitchSpeller`, `SpelledPitch`, `TransposedSpelling`: moved notes by the
  interval's letters, each section by its own semitones, an extra octave kept off the letter; `KeyChange`).
- `Pieces`: the piece as imported: `ImportedPiece` (`ImportedTrack`, `TrackHands`,
  `StartChoice`, `SourceFormat`), what each reader returns (`MidiImport`, `MusicXmlImport` and their records,
  `ImportReport`), `KeySignature`, the written marks (`SlurMark`, `AccentMark`), the musician's own phrases, the only phrases a piece has (0043: `OwnPhrases`, its boundaries, parts, names and the place stopped at, `Phrases`, `PlaceAt`, `Matching`, `Neighbour`, the shelf arrows' rule; `ToEnd` and `In(end)`, the last phrase closed at the piece's end, else the rest after the last boundary is unmarked; the edits in `OwnPhrases.Edits.cs`, `StartAt`, `Split`, `Remove`, `Move`, `Named`, `Remember`, `Placed`), the bars of a recording
  (`BarGrid`, `GridMeter`, `GridReference` and `GridBarNumber`: a grid taken from the piece's Notes, 0037; found and applied in `Import.Transcription`), `PageMap`, `Transcribed`, the player's
  `PieceMetadata` (`TitleOf`), `Bookmark` and `OriginalKind` (`OriginalKinds.FileKind`), where Notes came from
  (`NotesProvenance`, `ProvenanceSource`; `UnknownField` keeps a later build's field).
- `Import`: the readers: MIDI, MusicXML, scans (`Scan`; `ScanMerge`: engines' readings per staff, bar levels, settled by the page: `ScanEvidence`, `ScanAssembly`, `ScanMerge.Staffing` reads a reading's clefs; `ScanMerge.Variants`: a Check bar's other readings and crop box, v1.3 i-2, put in by `corrections.variant`; `ScanMerge.Meter`: homr's time signatures over the agreement of the printed-meter engines that wrote one, #647), a page no engine read put in later by `ScanJoin.Insert` (v1.3 i-1b, `ScanPageInsert.Into`, `Project.CanInsertPage`, the bookmarks and resume points (v1.5 i-7), the phrases, ideas, motifs and marks (r-2b, notes by `NoteEditLog.IdsMovedOn`) moved on by its length by `FollowedWork.Inserted`; its corrections carried by `NoteEditLog.CarriedOver`, `NoteEditLog.Insert.cs`; facade `scan.insert`, `ScanRequest.Insert.cs`), `StaffPitch` (steps, clefs, key alterations, MIDI of a written note: MusicXML, Vector, Scan), recordings (`Transcription`: `RecordingBars`, `GridSearch`,
  `TranscriptionOrigin`), PDFs (`Vector`), folders (a file's name read by `FileNameDetails`: `Of` for the folder import's
  suggestions, `CleanTitle` for a piece's title from its name, `PieceDetails`' fallback, one rule, v1.13 library-cards); the player's marks «что не так» (`Scan/ReadingMark`, kept in `ScanOrigin.Marks`) put into the next reading of the pages by `ReadingMarks.Apply` (hands, clef, octave, key, meter; «Как напечатано» step 3, c-14b1; triplets in `ReadingMarks.Triplets`, c-14b2), a bar read badly read again from another engine by `ScanMerge.ReadAgain` (`ScanBefore`: the page as read before and its bad bars, scan.join's "replace" with "bad"; marked `MusicXmlImport.ReadAgainMark`, flagged `ReadAgain`), and scan.join's fingerprint and variants taken after the marks with "file" (`ScanRequest.Marks.cs`: `SourcesSession.Marked` on a project and its piece, a variant written into its page by `ScanMergedPage.WithVariant`; each variant and each group of readings of a bad bar joins and imports the whole score again, as a mark from an earlier page holds on: a few such bars cost a few readings of the piece); the doubts they raise (`CheckFlag`, `CheckReason`, `CheckSource`).
  The MusicXML reader: `MusicXmlImporter` (file checks, part list) walks each part with `PartReader` (`PartFacts`;
  `.Writing`: how each note is written, `WrittenNotes`, `Spaces`);
  `ScoreBuilder` joins them with `ScoreNotes` (ties), `ScoreMarks` (rests, slurs, texts…) and `MusicXmlTimeline`.
- `Analysis`: facts (`MotifFact`, `FactRanking`; `PlacedFact`, the guitar's and the fingering's), harmony, keys, Piece DNA (its form: `FormAnalyzer`, the returns of
  the opening over the musician's phrases, runs of phrases that end on a full close, #365, 0043; how each phrase ends, `PhraseCloses`, the fact `phrase.close.N`; its metre lane `PieceDna.Meter.cs`; the chords a piece or section is built on,
  `MainChords`, the one rule the map's «Знакомство» and the assistant's digest read, v1.15; where a hand jumps, `HandLeaps`, the work strip's jumps, over `StaffHands`, within the felt beat, `FeltPulse` (also the score's note values and beams); the peak, `PieceDna.Peak.cs`, from the register, density and dynamics lanes alone; the work strip «Полоса работы», `WorkPlaces` (fast runs, a hand's travel and the jumps joined into places, the main ones numbered) and `PieceWork` (the verdict and every word of the strip, the memo's line), on the map as `PieceDna.Work`, measured by `SelectionSession.Dna` at the usual tempo, repeats not counted for notes heard); a place named by its role in the form, `FormPlaces` (the one rule: start, middle, end of a section by quarters, a passage across two, a phrase's end by its number; read by the work places, the closes `PieceDna.Cadences.cs` and the memo); the harmony's moves, `ChordProgressions` (successions of 2–4 clear chords, by their triads, heard again by section, what each section stands on, at most 3 for the piece; `dna` `harmony.progressions`, `sections[].stands`), the circle of fifths, `Transposition` (#351, v1.10: the one rule of moving notes,
  keys and spelling, `Of`, `By`, `Moved`, `Spelling`, `WrittenIn` (notes heard with no key written in the key worked out as moved), read by the view in another key and a draft's `transpose` step); an analyser's measuring apart from its fact sentences
  (W1.8, c-12b): `StructureAnalyzer` (recurrences, the musician's phrases as `PhraseSpan`s, new material, into `Measures`) and
  `StructureAnalyzer.Facts` (the sentences from `Measures` alone, no notes or meter); `HarmonyAnalyzer`: the chord model and finder in `Harmony.cs` (its beats, and a bar of one figure played twice and how it is read, `ReadFigure`, in `Harmony.Windows`) with
  `Measure` (into `Measures`: steps and cadence, bass moves and pedal, spreads, changes and shared notes), the motion's
  rules in `Harmony.Motion` (`Numeral`, `FunctionOf`, `RootedIn`, `CadenceOf`, `Steps`), the sentences in `Harmony.Facts` (also
  `From`, `InversionName`, `FunctionName`); `MusicalIdeas` (each idea measured into `ThemeFound`, `ContrastFound`,
  `SequenceFound`) and `MusicalIdeas.Facts` (the names, titles and lines); `MotifAnalyzer` by lens: `MotifAnalyzer` (`Analyze`, `Chosen`, `ReadKey`, the note values and grids),
  `.Melody` and `.Rhythm` (each fact measured into its own record; `Syncopations` as data), `.Character` (`AnalyzeCharacter`)
  and `.Texture` (`TextureMeasure`), their sentences in `.Melody.Facts`, `.Rhythm.Facts` and `.Character.Facts`, and in
  `.Facts` the key fact, `WithHand` and `Place`. Nothing finds phrases (0043: `Analysis/Phrasing` is deleted): `PieceStructure` reads the closes, the form and the motifs over `OwnPhrases` and has none without them.
- «Как сыграть» (v1.16, lane howto, plan items 1–3): `Analysis/HandFigures` (what each hand plays bar by bar, `FigureKind`, the chords as a move over `HarmonyAnalyzer.HeldLongest` and `ChordProgressions.Triad`, a sequence by `StructureAnalyzer.FindRecurrences`; fact `character.figures`), `Analysis/PieceWork.Selection` (the selection's places of work by the strip's rules, named by `FormPlaces`; fact `character.work`, which replaced `character.leaps`), both from `PlayingFacts.Analyze` (read by `SelectionSession.Understood` and the assistant's `RangeReading`); `WorkPlaces` counts `Dense` chords and `CrossRhythm` too, its places and runs joined by the jumps' one rule, `HandLeaps.Joined`; a broken chord, in a hand's figure and in the texture fact alike, is `MotifAnalyzer.MostlyByLeaps`; `Notation/DrawnSigns` (the signs the MEI draws in the selected bars) with its words in `Notation/SignCatalogue`, asked by `Facade/OpenPiece.Signs` for understand's "signs"; a place's bars in `FactPlace.Bars`.
- «Где ещё звучит эта гармония» (v1.17, lane harmony, plan items 1, 4в, 4г): `Analysis/HarmonyReturns` (the selection's move by the one chain rule, `ChordProgressions.Chains`, matched by step and function in the whole piece's chains, places named by `FormPlaces`; fact `harmony.returns`) over `PieceDna.HarmonyOf` (`PieceDna.Harmony.cs`: the key and harmony lanes alone), asked by `Facade/SelectionHarmony` (`Read`, since v1.18 with «Сам»'s hints) for understand's "returns" in the key shown (`Answer.Returns`, a fact's shape by `Answer.Fact`); a move's steps built once, `ChordProgressions.StepsOf` (a secondary dominant and its chord as «D к iv», `HarmonyAnalyzer.IsSecondaryDominant`); `HandFigures`' `FigureKind.Waltz` (a bass note, then the chord twice, by `Bar` in three or compound time).
- «Сначала сам» (v1.18, lane self): `Analysis/LineContour` (where the top line goes, its moves and peak; fact `tryFirst.contour`, its basis `MotifAnalyzer.LineBasis`) and `Analysis/TryFirstHints` (`Of`: the ladder's hints music-core can answer, in order; `FirstNotes` per hand by `SelectionFilter.ForHand`, `Key` from the key lane of `PieceDna.HarmonyOf`, `Chords` by `ChordProgressions.Chains` said by `HarmonyReturns.Said`), asked by `Facade/SelectionHarmony` (`Read`) for understand's "tryFirst" in the key shown, the harmony map read once for it and "returns" (its own class to keep these types out of `OpenPiece`'s coupling); the hint «Ритм», `Notation/RhythmLine` (a hand's notes struck together one stroke on a one-line staff per hand, `Clef.Rhythm`, written by `NotationGenerator.Generate`'s `rhythm`), answered by `Facade/TryFirstRhythm` for `tryFirst.rhythm`.
- «Аккорды по кругу» (2.0 stage 3, brief 4.4.15, canvas B-49): `Analysis/ChordRound.cs` (`ChordRound.Of`: the bars of a place from the harmony lane, each `Sounds`, `Silent` (no chord) or `Unnamed` (a chord too unsure to name, silent too), with the chord's symbol, words (`HarmonyMap.Name`) and pitches (`HarmonyMap.Voicing`, the scheme's own voicing); `Strokes`: one block chord per change of harmony, held over the bars that keep it, struck again at the place's start, marked inferred). Facade: `Facade/ChordRoundRequest.cs` (`Bars` reads the lane in the key shown with the doubt on recognised notes, as `SelectionHarmony` does; `Answer` is `playback.chords`), `playback`'s "of": "chords" in `OpenPiece.Playback`, whose request words and answer are `Facade/PlaybackRequest.cs` (`HandAlone`, `Write`: no pedal for a guitar version or the round). Tests: `Analysis/ChordRoundTests`, `Facade/ChordsFacadeTests`, the kept answer `tests/contracts/facade-answers/chords.json`.
- «Схема гармонии» (v1.19, lane core, plan items 1–3): `Analysis/HarmonyMap` (the scheme's types and `Of`: a stretch a form section, a long one cut at its closes home, the whole piece without a form, a later same letter `SameAs` the first), `HarmonyMap.Chords.cs` (a stretch's kind, its nodes by the scheme's `Names` (a move's names, `ChordProgressions.Named`, G and G7 one node) with their forms and voicings, steps along `ChordProgressions.Chains` named so, the bars in order with their closes, a descent's beads), `HarmonyMap.Moves.cs` (the successions heard again, `ChordProgressions.Recurring`, each claiming a step, their kind, the hand as the left hand writes it or `ChordReference.Nearest` composes it, where else, `PlacesOf`) and `HarmonyMap.Words.cs` (every word: chord names, move names, the hand's words, the lead's templates), on the map as `PieceDna.HarmonyMap` (`PieceDna.Scheme.cs`), made by `SelectionSession.Dna` over the doubted lanes and written by `Facade/DnaAnswer.Scheme.cs` (dna's "harmonyMap"); a spelled note said in words, `SpelledName.Said`; a chord spelled by its letters in the key, `ChordLabel.SpelledIn`.
- `Motifs`, `Variations` (the catalogue operations, `VariationChain`; `VariationFacts`: the diff, the Keep checks and the
  explanation's measures, `DiffMeasures` and `CopyMove`, with their sentences and `Length` in `VariationFacts.Explanation`; their opening sentences in `OperationTemplates`:
  `.Rhythm`, `.Melody`, `.Texture`, `.ByHand`), `Experiments` (`ExperimentCatalogue`, `TryChips`: the facts' chips, and `PlayNow`, the map's «Сыграть сразу», with
  `RunningOn` over a section not selected yet, read by `SelectionSession.PlayNow` for dna's "playNow").
- `Notation`, `Playback`: the notes as written and heard (`Playback/ClickPattern`: the metronome's one click-pattern rule, brief 4.4.8: what of the bar clicks, `ClickWhat`, each place's `ClickLevel`, bars of clicks and of silence, a bar of it, `Bar`, and its places over a piece's bars from the bars' origins, `Clicks`, the beat a dotted quarter where the meter counts in them; on the facade `Facade/ClickRequest` answers `metronome.clicks` for the metronome's own clock and `playback.clicks` for the engine's click with the notes, so the two never differ; the roll's data `PianoRollData`, with `VoiceNames`: upper and lower Stage 3's rhythm (brief 4.4.12 to 4.4.14, 4.6.9): `Playback/RhythmSound` (the rhythm without pitch, each hand's strokes on one piano pitch, `playback` "of": "rhythm"; the same strokes are the two hands' lanes), `Analysis/BeatCount` (the count over the notes, in the beat `ClickPattern.BeatTicks` counts), `Analysis/PlaceRhythm` (`PlaceRhythm.Of`: the bar patterns that repeat, `RhythmPattern`, and the syncopations, from the rhythm facts' own measures: `Analysis/BarRhythm`, the bars that go by one rhythm, `BarRhythm.In`, which the rhythm facts read too, and `MotifAnalyzer.SyncopationPlaces`), answered by `Facade/RhythmRequest` (`rhythm.count`, `rhythm.hands`, `rhythm.place`, with their calls' list, `Calls`, which `CallRegistry.OnPiece` takes). `Facade/PlaybackRequest`: the `playback` call's words and answer (`HandAlone`, `Write`); `OpenPiece` only chooses the notes that play.
  voice where the file says which, v1.5 #330); `Performance`: versions compared (`PerformanceComparison`:
  `NoteMatcher`, `DifferenceClassifier`, `BarComparison`) and kept (`SavedPerformance`, `PerformanceSource`); the player's
  corrections carried to a new reading of the same pages (`ReadingCarry`, «Как напечатано» step 2: the two readings matched
  once by `ReadingMatch`, onsets by `PerformanceAlignment.AlignOnsets`, bars by their music; wired by
  `SourcesSession.CarriedOver` on sources.notes.recognise).
- The notation writer: `NotationGenerator` (`FromMidi`, `FromMusicXml`, `Generate`) composes `NotationPlan`
  (parts and bars: `WrittenBars`, `PartPlan`, `MeasurePlan`), `StaffVoices` (staves, clefs, voices), `TupletBeats`,
  `HeardRhythm` and `HeardOnsets` (notes heard; for a recording's own notes the pedal holds a note on, `PlaybackPedal.Release`, a version's pedal from `PerformancesSession.Pedal`, v1.8 з-3а), `ControlPlan` (`ControlEvents` from `PlayingMarks`,
  `TempoMarks`), `StaffLayout` with `BarValues` (a recording's own staff, `StaffPlan.IsRecording`: common syncopations as one value, `ValueGrid.Beat`, never for rests or variations), `Beaming` and `BarAccidentals` (a staff in a bar,
  `LayoutElements`), and `MeiWriter`. «Как напечатано»: `PrintedNotation` (the source record by note id) and
  `PrintedBars` (`PrintedCell`, `PrintedTuplets`) pick the bars of a staff written as printed, `PrintedLayout` lays them out;
  `StaffPlan.TakePiece` numbers the pieces of ids in both ways.
  A guitar's staves (0038): `FrettedNotation` (a staff in the treble clef an octave down, `Clef.Treble8`, and/or
  tablature, `Clef.Tab`, each note's `TabPlace`, the `ChordSymbol`s), `Generate`'s `fretted`, written by `MeiWriter.Tab`
  (`tabGrp` with `tab.course` and `tab.fret`, `harm type="inferred"`).
- `Fingers` (version 1.10, decision record 0039): the piano fingering, a view never saved. `CheapestPath` (the Viterbi over groups with a carried value, shared with `Guitar.Fretboard.Lay`), `PianoFingering` (one hand under every strategy asked: groups, ways in key order and the player's fingers fixed worked out once, each strategy weighing them; `Step` and the rules; `.Search`: the keys, what a path carries, the pair costs kept per group), `FingerSpans` (Parncutt 1997 by `HandSize`), `FingerRules` (`FingerRule`, `FingerWeights` per `PianoStrategy`, `FingerCosts`), `FingeringSuggestion` (both hands, strategies that differ, hands inferred, confidence; `.Facts`: `fingering.*`). Facade `fingering.suggest` in `OpenPiece.Fingering` (`FingeringAnswer`); `fingering.set` "fingers" (`MarksSession.WithFingers`); `<fing>` by `MeiWriter.WriteFingers` from `WrittenFinger`, since 2.0 stage 3 only a guitar version's (the piano's digits are the page's layer, 0039's note of 22 Dec 2026); `FingeringSuggestion.KeyPoints` (the notes a way's digits are written at, the answer's "key"); the way «phrases» only with the musician's own phrases ("ownPhrases"). «Помощь в чтении» (2.0 stage 3): `Analysis/ReadingAnchors` (the reference notes: the first of each hand, after a leap by `HandLeaps.Landings`, on ledger lines), facade `reading.anchors` (`Facade/ReadingRequest`); understand's "signs" carry "bar" and "tick" (`DrawnSign.Bar`).
- `Guitar` (version 1.9, я-1, decision record 0038): the guitar version, a view worked out from the notes and never saved.
  `GuitarVersion.Of` (with `.Facts`, ids `guitar.*`, and `.Notation`) over `GuitarInstrument` (tuning, frets, capo;
  `GuitarRequest`: level, capo, `FingeringStrategy`; `GuitarDisplay`), `GuitarLines` (the melody: `MotifTexture`'s top
  voice in an octave, notes folded one by one; the bass: the lowest note struck a chord in a bar; `ArpeggioBars`),
  `GuitarChords` (the harmony finder's chords at the lead sheet's pace, a seventh only passing notes carry named as its
  triad), `ChordShapes` (open and movable shapes, `BestCapo`; `ChordShape.BaseFret`, where a diagram starts) and
  `Fretboard` (the notes at an onset with their bass options, `FretGroup`, laid by a Viterbi path, `Lay`, with the other
  places each note could take, `Alternatives`); `GuitarVersion.Placed` lays a guitar draft's notes where the draft keeps
  them (`Chosen`: the player's, v1.9 я-2); `GuitarFingering` (v1.10, 0038 section 9): the left hand's finger of each note
  and the hand's positions, derived from the places by `GuitarVersion.Fingering()`, written as `<fing>` by
  `GuitarVersion.Notation`'s `fingering` (`WrittenFinger.Below` for the bass; `MeiWriter.WriteFingers` in the tablature
  by `tab-` ids), told by `guitar.positions`.
- `Projects`: `Project`, a file per part (`Project.Originals`, `.Bookmarks`, `.ResumePoints`, `.Performances`,
  `.Assembly`, `.Check`, `.Settings`, `.Observations`, `.Sources`, `.Linked`, `.Recording`: a recording only, `.Drafts`),
  records apart (`ProjectSummary`, `SavedMotif`, …); new entity ids from the caller's `IdSource` (`Random` on the iPad, `Numbered` in tests, #317) and a numbered project id re-keyed by `ProjectIds.Rekeyed` (kept in `Project.FormerIds`); the musician's phrases in the file (`File/PhrasesCodec`, version 25) and the phrasing of an earlier file read into them with what it held kept for a way back (`File/Legacy/PhrasesBefore25`, 0043); `OriginalOperations`, `NotesOperations` (`MakeWorking`: the work in
  ticks follows the music by bars, `FollowedWork` over `ReadingMatch`, v1.5 c-11b); originals
  (`PieceOriginals`, also the provenance the data shows), parts, `ProjectSync` (its `Resolve` merges two copies per
  entity by `ProjectMerge` over the file's JSON, with `SourcesMerge` for Notes, corrections, versions and drafts, and records
  `MergeConflict`s; `MergeRules` says how each part of the file merges, `MergeCheck` is the merge's self-check, c-17a; a guitar draft's «другая струна» of both copies joined, v1.9 я-2), `PieceDetails`, `PieceOrigin`;
  `Projects.Playlists` (version 1.7): the library's playlists, a file of their own (`PlaylistsFile`, docs/playlists-file.md; `PlaylistsEnvelope`, the public envelope the API checks), `LibraryPlaylists` (the edits, `Moved` from the pieces' `metadata.playlists` into the playlists there, `Joined`: one playlist a name), `PlaylistsMerge` (three-way by playlist id, `Resolve` the copy saved last winning);
  `ProjectFile` (`Read`, `Write`, `Save`: refuses a file of a later version, `NewerFile` on `Project.Newer`, opened
  read-only since version 18; version 21 since 1.9, with a guitar draft (0038 section 8); version 20 since 1.8, with a recording's frame from the Notes (a Notes' `frameReference`, `frameEntered`; 0037); version 19 since 1.7, with the piece's «Ноты крупнее» step `Project.LargerNotes`, its
  rule in `LargerNotes`: 0 to 10 steps of 10 %, clamped on reading) over `Projects.File` (a `*Codec` per part, `UnknownEntities` with `Unknowns`, which also
  keeps the unknown fields of workspace entities, `Legacy`); `ScanOrigin` keeps the PDF pages no engine read (`Unread`,
  `ReadPages`); `Projects.Drafts`: `Draft*`, `PlaceResult`,
  `PlaceTechniques`, `VariantRecording`, `DraftSeams` (with the register), `DraftBridges` (bridge candidates at a
  seam), `DraftAnchors` (anchors the player confirms), `OnRecording` (the stretch of a recording that is a place's
  music, «Найти на записи»), `PlaceLength` (a place's base cut again over other bars), `TechniqueCarry` (a приём carried
  into another place as a variant); a place's order is `Draft.WithPlaceAt` (`Draft.Reshaped` drops what a seam lost);
  the guitar draft (v1.9 я-2, 0038 section 8): `GuitarDraft` (`Start`, `Of`: its version with the draft's places over
  the engine's, `Moved`: «другая струна», `Joined`: the other copy's in the sync) over `DraftGuitar` (`GuitarPlace`) and
  the step `DraftString`.
- `Assistant` (its tools; the digest `FactsDigest`, `.Piece`, `.Draft`, with nothing of the musician's phrases until the consent names them, 0043 section 5: `OpenPiece.Assistant` gives `AssistantPiece` no structure; the template's `NearestFacts`; the answer's links: `AnswerTerms` (the closed list of terms), `AnswerActions` (the actions under an answer, by the facts it cites); `.Drafts`, in a
  draft: `DraftScope`, `DraftTools`, `DraftProposal`), `Analytics`
  (`AnalyticsCatalogue`), `Settings` (`SettingsCatalogue`), `Accounts`, `Invitations`, `Assembly`, `Export`;
  `Words.cs`: the sentences in both languages, with `Words.Music.cs` the one module of the words they share (W1.8, v1.6 c-12: bars, their cases and runs, intervals, key signatures, the English article and count, a list cut short; internal); `JsonWrite.cs`: the JSON primitives of the answers and the file (D16).
- `Facade`: `MusicCoreFacade` (0020), the one entry point: `Open`, `Call(piece, name, json)`, `Close`, `Version`,
  `Contract`; made with the `IdSource` its pieces take ids from (`OpenPiece.Ids`, `OpenDocument.Ids`, `SessionPiece.Ids`), and `open` with "onlineIds" re-keys a numbered project not saved online. `Call` dispatches by `CallRegistry` alone: each call's name, handler (`FacadeCall<T>`) and `CallFlags`,
  gathered from the `…Calls` lists each feature keeps beside its handlers (the piece's in `OpenPiece.Calls`, a nested
  partial class that reaches its handlers, its lists in `OpenPiece.Dispatch` and, for the selection, the corrections, the sources, the performances and the marks, `OpenPiece.Selection`, `OpenPiece.Corrections`, `OpenPiece.Sources`, `OpenPiece.Performance` and `OpenPiece.Marks`; `SourceRequest.Calls` on both kinds of piece through `SourceOwner`, in
  `SourceRequest.cs`); the receivers `PieceCall` and `DraftCall` are in `FacadeCall.cs`. One name is read outside the
  registry: `drafts.add` with `file` (`CallOnDrafts`), answered before a draft's owner is looked for. `CardRequest` answers `project.card` without a piece (2.0, the library's lines): a project file's or a carried piece's key (`PieceDna.OpeningKey`, marked inferred), meter, usual tempo and its last resume point's bars, read-only (`OpenedProject.Read`). `OpenPiece*` and `OpenDocument` (no notes: a PDF or a recording) hold an open piece;
  the typed sessions (W1.7) in `Facade/Sessions`: `SelectionSession` (the selection, what was understood, the Try chip,
  the chain, the working motif; a save keeps the working motif's other variations, another passage is saved beside it,
  #821) owns its state, reads the piece through `SessionPiece` (`OpenPiece.State`), takes typed
  values and returns typed results, no request, JSON or clock; its JSON adapter is `OpenPiece.Selection` (`Calls.Selection`);
  `CorrectionsSession` (the note editor's draft, the draft or variant accepted last, the corrections' layer; each
  correction answers the edit log, which the open piece keeps) answers `BarCorrections` (`Answer.Corrections`), its
  adapter `OpenPiece.Corrections` (`Calls.Corrections`, every call's bar read before anything changes);
  `SourcesSession` (the drafts kept for drafts.undo; the PDF kept in the piece, the notes read from it, relink, the
  iPad's mark, «Распознать ещё раз» with the corrections carried over (`CarriedOver`), each answering the project it makes, the time taken as `now`) answers `KeptFile`,
  `ReadScore`, `DocumentVersion`; the working notes' marks placed on the new reading and carried (`Marked`, `WithMarks`, `MarksCarried`); its adapter `OpenPiece.Sources` (`Calls.Sources`, reads «now»; `Changed` for the drafts);
  `PerformancesSession` (no state: the versions added, compared, their layer, bars taken and restored, dismissed, renamed,
  each against the printed notes `OpenPiece.Printed` and answering the project it makes; `OpenPiece.RefreshNotes` reads the
  notes again) answers the comparison (`Answer.Performance`) and `AddedVersion`; its adapter `OpenPiece.Performance` (`Calls.Performances`);
  `MarksSession` (no state: ink, margin notes, highlights, fingering, the bookmarks and their categories, the Structure
  bookmarks, a bookmark's default title by its bars, each answering the project it makes, the time taken as `now`); its
  adapter `OpenPiece.Marks` (`Calls.Marks`; the resume points, ideas, settings and Check stay in `OpenPiece.Project`);
  «Ноты крупнее»: `largerNotes`, `largerNotes.set` in `OpenPiece.LargerNotes` (listed in `Calls.Project`);
  «Другая тональность» (v1.10): `OpenPiece.Key` reads "semitones" once (`SemitonesOf`, `InKey`: a `KeyView` of the notes,
  keys and spelling moved by `Transposition.By`) for notation, playback, roll and guitar.view, and answers notation's
  "key"; a draft open to be shown writes its moved notes by `DraftMusic.Spelling` (`OpenPiece.ShownSpelling`); the
  whole-piece draft in a key is `drafts.newInKey` (`DraftRequest.NewInKey`: `Started(whole, semitones)`, a `transpose`
  step, named by `DraftLabels.InKey`), as drafts.newGuitar with "semitones";
  the playlists on piece 0: `PlaylistsRequest` (`playlists.*`, its `Calls` in `CallRegistry.WithoutPiece`; ids from `MusicCoreFacade.Ids`);
  the time of a call is read once, `Request.Now` («now», else the clock) and `Request.SentNow` (project.save), by the
  adapters only (D15); the one exception is sync.online's «now», read as its other times are (`SyncRequest.Time`);
  check.mark and check.unmark in `ReadingMarkRequest` (with check's "marks");
  `Request` reads a call's JSON; `Answer*` write the answers by hand (NativeAOT), a file per feature (`Answer.cs` the shared
  shapes; `.Piece`, `.Understanding`, `.KeyCircle`, `.Dna` (the form's sections; the map itself is `DnaAnswer`, its own class since v1.15 to keep the map's types out of `Answer`'s coupling), `.Variation`, `.Notation`, `.Playback` (play; the roll in `RollAnswer`), …), a
  stroke, filter or key signature through `ProjectFile`; what a `notation` request asks (`NotationRequest`, its own class, which reads the request alone: the score for reading, the top staff alone, the bars, the ossias); the musician's phrases: `OpenPiece.Phrases` (`phrases`, `phrases.edit` with its Undo by `restore`, `phrases.neighbour`, each phrase's `splitLetters`, the alphabet of its parts with one more; `places.compare`, two places bar by bar, read and answered by `PlacesRequest`, its own class, over `Analysis/PlaceComparison`: bars paired in order, a pair the same when its notes start, last and sound alike, a pickup against a whole bar paired from the bar's end),
  `OwnPhrasesAnswer`; the guitar version: `guitar.view` in `OpenPiece.Guitar`, `GuitarAnswer`; the guitar draft: `DraftGuitarRequest`
  (`drafts.newGuitar`, `drafts.guitar`, `drafts.guitarString`); the drafts list of the sources: `DraftsAnswer`; drafts:
  `Draft*Request` (`DraftRecordingRequest`: «Найти на записи», and since v1.5 a new draft's passage, `FindNew`, `WithStretch`; `DraftLengthRequest`; `DraftCarryRequest`), `MusicCoreFacade.Drafts` (v1.2 collage: another piece's `file`, `DraftRequest.AddTo`; assistant:
  `DraftAssistantRequest`), `ShownView`.
- The path memory (v1.16, lane path, decision record 0040, project file 22): `Projects/PathMemory` (`PathDoor`, «Сам» `TryFirst` since v1.18 and project file 23; `PathPlace`; no next door is advised since 2.0, brief 4.3.17, so `Next`, `Passed` and `Tried` are gone and the four older doors stay only so that kept files read; `PathMemory.Step` joins a span's place or starts one, at most `MaxPlaces`; `Ordered`, `United`, `Latest`; `Merged`, three-way place by place; `WithPathStep`, an extension so `Project` stays below its coupling limit), `Project.Path` (`PathPlaces`); kept by `WorkspaceCodec` (`workspace.path`), followed by bars in `FollowedWork.Followed`, merged on the project in `ProjectMerge` (`MergeRules.PathPath`, held by `MergeCheck.Passed`), compared in `SamePiece`. Facade `path` and `path.step` in `OpenPiece.Path` (listed in `Calls.Project`), which calls `Facade/PathAnswer.cs` (`PathAnswer.Step` keeps the door, `PathAnswer.Places` writes the answer; its own class to keep the path's types out of `OpenPiece`'s coupling), each place named by `Analysis.FormPlaces` from `Structure.Sections`, its bars by `BarRange.Of`.
- Labels of приёмы (v2.0 «Лист на пюпитре» PR 7, decision record 0044, project file 25 in place): `Projects/PlaceLabels.cs` (`PlaceLabel`, a span, a name and when; `PlaceLabels`: `Clean`, `Key` (case and ё as е, the one rule of the same name), `Ordered`, `At`, `Added`, `Removed`, `Renamed`, `Deleted`, `Merged`, three-way label by label, by `Projects/ThreeWay.cs`, the keyed three-way merge with no conflict it shares with `PathMemory.Merged`), `Project.Labels` (`Project.Labels.cs`); `Projects/LabelCatalogue.cs` (the library's catalogue gathered from the pieces' labels: `Labels` by the number of places, `Recent`, `Search` and `NewName`, `Places` by `LabelOrder`, `Next`); kept by `WorkspaceCodec` (`workspace.labels`), followed by bars in `FollowedWork`, merged on the project in `ProjectMerge` (`MergeRules.LabelsPath`, held by `MergeCheck.Labelled`), compared in `SamePiece`. Facade: `labels` and `labels.edit` in `OpenPiece.Labels` (listed in `Calls.Project`); on piece 0 `Facade/LabelsRequest.cs` (`project.labels`, `library.labels`, `.search`, `.places`, `.next`, and `library.labels.edit`, a rename or a delete in every file at once, all or nothing; `Edited`, the one reading of an edit, and `StateOf`); answers in `Facade/Answer.Labels.cs` (`Answer.Labels` with bars and the phrase's name, `Answer.LabelState`), `project.summary`'s "labels" in `Answer.Project`.
- A recording's segments and sound (v2.0 stage 2, lane format, decision record 0042, project file 24): `Projects/RecordingWork.cs` (`RecordingSegment`, a saved segment or, with no end, a mark at a point, its name cleaned by `PageBookmark.Clean`; `RecordingSound` with the limits, named here alone, `AsRecorded`, `WithPitchReset`, `Clamped` for a value read; `RecordingWork`, the one list in time order and the sound, with `Add`, `Restore`, `Change`, `Remove`, a segment held to the recording's length only there, `IsWithin`; `RecordingWorks`: `Project.RecordingOf`, `WithRecording`, `RecordingsOnto`, the work moved to the id the united originals know the file by), kept by the original's id in `SourcesLayer.Recordings` and on `RemovedOriginal.Recording` (moved there by `OriginalOperations.RemoveOriginal`, back by `AddOriginal` of the same file, and in a merge by `SourcesMerge.WithTombstones` where the other copy revived the recording); written and read by `File/RecordingCodec` (`segments` and `sound`, the last known fields of an audio original's entry, called by `OriginalsCodec`; a later version's file keeps both raw at `ProjectFile.RecordingsPath`); the player's fields in `ProjectSync.Fields`, merged in the file's JSON by `MergeRules` (`originals.segments` by id, `originals.sound` setting by setting, `ProjectMerge.Json` giving an absent `sound` as no setting changed), compared in `SamePiece`. Facade `recording.segments`, `recording.segment.add`, `.change`, `.remove`, `recording.sound.set`, `.reset` in `Facade/RecordingRequest.cs` (`RecordingRequest.Calls` on `SourceOwner`, registered beside `SourceRequest.Calls` on a piece with notes and one without), each answering the recording's whole state. Tests: `Projects/RecordingWorkTests`, `RecordingWorkFormatTests` (golden `v24-recording-work`), `RecordingWorkMergeTests`, `Facade/RecordingFacadeTests`, the answers in `tests/contracts/facade-answers/recording.json`.

## The native build (`src/ipad/Core`)

`Exports.cs`: the C functions `ml_version`, `ml_open`, `ml_call`, `ml_close`, `ml_free` (`include/motifflab_core.h`)
over one `MusicCoreFacade` with random ids (`IdSource.Random`); no exception crosses them. `build.sh` packages the xcframework (the `iPad` workflow, on a
Mac); `check.py` calls a published library. The app's side: `Platform/MusicCore.swift`, `PieceCore.swift`.

## Tests

- `tests/backend/Unit/MotiffLab.MusicCore.Tests/<Folder>`, one folder per source folder; `Facade/` for calls,
  `Golden/` for saved project files of every version (`ProjectFileGoldenTests`, a later version in its `.Newer`), `<Folder>/Golden/*.txt` for what real
  pieces give (`TextGoldens`); all written again with `MOTIFF_UPDATE_SNAPSHOTS=1`.
- A recording's notes written by the piece's Notes (decision record 0037, v1.8 з-3): `Performance/RecordingFrame` aligns
  the notes heard (`PlayedNotes.Of`) with the Notes (`PerformanceAlignment`; the 12 transpositions when fewer than half match as written),
  splits the anchors into runs that follow the Notes forward (a stretch of more than two bars without anchors, or music
  skipped), aligns each long gap again against the Notes played before it (a repeat), and lays the Notes' bars as played
  (`RecordingFrame.Bars`: bars of whole beats, inserted bars «12а», a stretch «вне опоры» on the 0016 tracker
  `RecordingBars.Track`, the player's metre and pickup laying the bars again where they differ); the result is a `BarGrid`
  with its `GridReference`, applied as any grid (`RecordingBars.Apply`, keys from the Notes). Below 50 % matched it
  refuses with the reason and `RecordingFrame.Heard` falls back to `RecordingBars.Heard` with the player's entries
  (`GridHint` with `Pickup`; its tempo also chooses the 16ths of a bass beat). With the frame (v1.8 з-4, 0037 section 7): each
  written bar's rhythm in the Notes (`Pieces/BeatPlaces`, `GridReference.Places`: where notes start within a beat, the nearest
  within an eighth of a beat), written by `Notation/HeardPlaces` («Для чтения», `NotationGenerator.Generate`'s `places`:
  the onset's place unless it leaves the chord before it or its own shorter than the bar has, a triplet of the Notes as a triplet), and the grey notes (`GridReference.Overtones`, `OvertonesLine`; the comparison's
  `PerformanceComparison.IsLikelyArtefact`). On the facade (v1.8 з-5): `Facade/FrameRequest` reads "reference" and "entered" (`LiveTempoRequest.Entered`; the hint's "pickup"), writes the notes heard on the frame or guessed (`RecordingFrame.Heard`, `.Guessed`: the player's entries, then the Notes, then the guess; Notes no longer in the piece guessed with `FrameFound.NotesRemoved`'s refusal, v1.8 р-1), answers "frame" (the ⓘ: applied, reference, honesty line, grey notes, refusal, entered, the Notes offered; the frame call also "offered" and "signatures" with each bar in 16ths always, `FrameRequest.Choices`, also on a piece with no notes yet via `OpenDocument.Calls`; an entered pickup of a bar or longer refused, `LiveTempoRequest.Entered`, `TimeSignature.BarSixteenths`) and sources.notes.frame (apply or switch off on notes already recognised, reopening the piece); `OpenPiece.Generate` passes `GridReference.Places`, notation answers the grey ids as "artefacts"; `CheckFlag.FromTranscription` flags the frame's seams (`ReferenceLeft`, `ReferenceBack`, `ReferenceJump`, `CheckFlag.Describe(words, TranscriptionOrigin?)` with the Notes' numbers). Kept in the project file 20 (`Projects/File/ReferenceCodec`: the Notes entry's `frameReference` with `GridReference.Notes`, `Sha256`; `frameEntered`, `TranscriptionOrigin.Entered`).
- How a recording's notes are written, measured (v1.8 з-1): `Import/Transcription/RecordingMeasure` (the plan's measures:
  downbeats on bar lines, bars and pickup, ×2 tempo, notes at their bar and beat, readability against the print, the
  guards), `RecordingTruth` (what was played: beats and deliberate deviations), `RecordingVariants` (now, A0, and
  A1's upper bound, the truth grid laid from the exact beat map; `a0-player`, the player's metre, tempo and pickup;
  `a1`, з-3's frame from the Notes; `a2`, з-4's with the Notes' rhythm, no worse than `a1`; a frame's notes are in their bar by their
  numbers in the Notes, its pickup the Notes' bar «0» after free playing); `RecordingMeasureTests` keeps the
  reference recordings' numbers as a ratchet (`Golden/recording-measures.txt`: worse fails, better fails until written
  again), `RealRecordingMeasures` measures Andrei's recordings from the project folder and `RecordingScoreDump` writes a
  score for `Fixtures/make_case.py`, both by hand (`ByHandFact`, skipped without their environment variables).
- The wire contract: `tests/contracts/facade-calls.json` and the calls of `docs/facade-contract.md`, both checked
  against the registry and the facade's answers (`FacadeCallsContractTests`; the Swift scan
  `tests/shared/facade-calls-contract.test.mjs`) and the answer fixtures `tests/contracts/facade-answers`
  (`FacadeAnswersContractTests`, written again as above).

## Which namespace uses which

No two namespaces use each other, even round a loop, by `using`, code or `cref` (a comment names a higher one's
type as text). Bottom up: `Time`, `Events`, `Motifs`, `Pieces`, `Import`, `Playback`, rules (`Analysis`,
`Notation`…), `Fingers` (layer of `Notation`), `Experiments`, `Assembly` and `Guitar` (which writes through `Notation` and takes `Fingers.CheapestPath`), `Projects`, `Assistant`, `Facade`; kept by `dependencies` (`CORE_LAYERS`), which counts a sub-namespace
as its parent.
The root's classes (`Words`, `JsonWrite`) are called by their name, never through `using static`, which the check
reads as a namespace.

## What is public

Only what another project uses, and the types its public signatures name; the rest is `internal`, seen by
`MotiffLab.MusicCore.Tests` (`InternalsVisibleTo`). The API uses `Accounts`, `Assistant.Conversation`, `ProjectFile`
(`ReadEnvelope`), `ProjectEnvelope`, `ProjectSummary` and `Words`; its tests also `Project.Create`, `ProjectFile.Write`
and the assistant run in-process (`AssistantPiece`, `AssistantContext`, `TurnRunner`, `FactsDigest`, `PieceImporter`);
`src/ipad/Core` and the acceptance tests `MusicCoreFacade`. W1.12 made it so (done, v1.5), a layer at a time, top
first: `Facade`, `Assistant`, `Analytics`, `Projects` (c-12w), then `Experiments`, `Assembly`, `Notation`, `Variations`,
`Invitations`, `Analysis`, `Performance` (c-12w2: public stay the analyses, facts, phrase levels, variations and saved
performances the project and the assistant name), then `Import`, `Playback`, `Pieces`, `Motifs`, `Export`, `Events`,
`Time`, `Settings` (c-12w3: public stay what the API's tests use, `PieceImporter` with its result, `ImportedPiece`,
`Tick`, `TickSpan`, and the notes, motifs, imported records, marks, edit log and provenance the layers above name;
`Playback`, `Export`, `Settings` are all internal); `Accounts` and the root stay public. A new type is `internal` unless one of these needs it. A theory
test takes an internal enum by its name (`nameof`, parsed in the test), since xUnit runs public methods only.

## Rules not to break

- No other project, web, cloud or AI package; no floating point for time.
- Every note keeps its provenance and confidence; what is inferred says so. Variations are pure: same input and seed,
  same notes and diff. A phrase edit never moves the selection or a bookmark; no analysis sets or finds a phrase (0043).
- A session's state is written only by the session's own methods; its adapter reads the request and writes the answer.
- A call is a registry entry in its feature's list, never a name compared elsewhere; a new one goes into
  `facade-calls.json` and `docs/facade-contract.md` (written again as above, its history line by hand); a change to the project file or to an answer the app reads is Andrei's
  decision 3 (`ProjectFile.Version`, `Contract`).
- Analytics events are built only from `AnalyticsCatalogue`; sentences come in both languages from `Words`.
