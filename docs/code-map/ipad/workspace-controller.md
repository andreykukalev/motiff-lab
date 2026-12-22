# Code map: iPad `Workspace/`, the score's controller

- `PhrasePlace.swift`: `PhrasePlace`, the musician's phrase or one of its parts as a place: its ticks, number («3б»),
  name, bars, the block's title (its name alone, «тема», else «Фраза 2», «Часть 3б») and what VoiceOver says; `PiecePhrases.place(selected:)`
  (a selection that is exactly a phrase or a part), `place(phrase:part:)`, `place(at:)`, `rememberedPlace`.
- `ScoreLabelMarks.swift` (2.0 PR 8): `ScoreLabelMark` and `ScoreController.showLabelMarks`, `drawLabelMarks`: the
  signs of the labelled places given to the page (`labelMarks`), drawn again after each layout (`ScoreRender`), none on
  a view only shown; a sign's tap is told to the piece's screen (`labelTapped`, from `ScoreMarks.markTapped`, which
  moved there from `ScoreController.swift`).
- `ScorePhraseMarks.swift` (the musician's own phrases, 0043): `ScoreController`'s part of the phrases' signs:
  `phraseMarks` (what the page's `phraseMarks` draws: each phrase's number, ticks, name, parts and the label VoiceOver
  reads; `end`, where the piece ends, the boundary tool's last stop; with `phraseTool` the bars' starts and the boundary's words; none on a view only shown, `OpenPiece.shownOnly`),
  `pickPhrase`, `pickPart` and `pick(_:)` (a tap on a number or a letter: the phrase or the part as the place, a replace
  with «Вернуть»).
- `ScorePhraseEdits.swift`: the musician's phrases edited through `SelectionModel` (`phrases.edit`):
  `PhraseBoundaryEdit` (the tool's set, remove and move as requests), `editBoundary` (tells `boundaryEdited` what was
  before), `startPhrase`, `selectWholePhrase`, `editPhrases` and `stepPhraseEdit` (Undo and Redo of an edit, both say
  whether they did it), `drawPhraseMarks`, `showPhraseSplit(at:)`, `setBarBeats`. `phraseTool` on `ScoreController` is
  the one owner of whether the boundary tool is on.
- `ScorePractice.swift` (v1.2 i-4): `playSelection`, the selection just made played looped (Цикл on) or once, which
  `loopPlace` and the assistant's practice action use; `practiseSuggestion` (the chip of `practice.suggest`: bars, tempo, hand).
- `ScoreColouring.swift` (v0.10 d-5, finding 31): `ScoreController`'s part of the pen's colour bars (`PenScore`'s
  `colouringChanged`, `colourBars`, `uncolourBars`, `recolour`): the change `Marks/HighlightPaint` works out, sent to
  music-core as `highlight.remove` (ids found by value) and `highlight.add`, drawn at its last call and answered to the
  pen for its history; `recolour` sends a step's change again for the Pen's Undo and Redo (v1.4 i-5).
- `ScoreController.swift` (574 lines since v1.6 i-10b): the root's own state (the piece, the pages in view, the playhead
  away, the problem and notice lines, `rendered`, the stored values the parts below read), the web view and its
  `MessageRelay`, the notes' last picture (`picture`, `holdPicture`, `keepPicture`, `NotesPicture`, v1.12), `show`,
  what the page reports (`handle`: the selection's events and
  the marks tapped), the notes engraved again (`setPieceTempo`, `notesDidChange`, `engraveScore`) and drawing Check's
  flags (`drawChecks`). The models: [`selection.md`](selection.md), [`playback.md`](playback.md), [`sources.md`](sources.md)
  (`SourcesModel`, through `SourcesScore`, v1.6 i-10), [`ink.md`](ink.md) (`PenModel`, through `PenScore`),
  [`marks.md`](marks.md) (`MarksModel`, through `MarksScore`, v1.6 i-10b; `CheckModel`, through `CheckScore`, v1.6 i-8);
  `FocusModel` through `FocusScore` (v1.6 i-10b).
- v1.6 i-10, the root's parts by concern (each touches only the page and the models it names): `ScoreSelecting.swift`
  (selecting by a span, beats or bars, clearing, the band drawn, the beat lines sent, `showSpan`, `askLabel`,
  `bookmarkTitle`, the selection's Undo and Redo, `selectPassage`); `ScoreMarks.swift` (the root's side of `MarksScore`
  since v1.6 i-10b: Check's drawer, slate, the versions drawn, and `changeMarks`, `applyLayers` for `PenScore` and
  `CheckScore`); `ScoreFocus.swift` (the root's side of `FocusScore` since v1.6 i-10b: the version shown, the page held
  still, `enterFocus` for a bookmark and the resume point); `ScoreInput.swift` (strokes and the
  eraser in the page's pixels, `applyInput`, `penOn`, `penTurned`, the mode sent, the handles on screen, the live style);
  `ScoreRender.swift` (`RenderQueue`, one render at a time; `scheduleRender`, `render`, v1.7 e-6);
  `ScorePageLayout.swift` (room for drawers and the menu, the outline, a page or a tick in view, Insights' rings);
  `ScorePlayheads.swift` (where the player is, the playback position drawn); `ScoreVersions.swift` (the root's side of
  `SourcesScore`: what follows the versions drawn, Check after a version added, a version's bar heard, a marker's way
  to Sources). `BundleSchemeHandler` is Platform's.
- `ScoreScreenViews.swift`: `ScoreController`'s `whenRendered`, `viewPlace`, `showPlace` (where the page is scrolled,
  as a place in the notes), `arrive` and `tickInView` (resume, #327).
- `ScoreUnreadPages.swift` (v1.5 i-7): a scanned PDF's pages no engine read, their marks among the Check flags
  (`CheckModel.adding`, E-scan-1); v1.6 c-14a: from the project file's `unreadPages` when the queue has no item.
- `ScoreMarkedReading.swift` (v1.6 c-14b3, the 1.6 plan's decision 15): «Распознать заново с отметками». `MarkedPages`
  (the notes' pages a mark «что не так» lies on, with their PDF page and bars read badly, none when the notes' pages and
  the PDF's disagree; the working notes' music from the project file `project.save` answers), `MarkedPlan` (what a
  reading reads, found before the press: `MarkedReading.plan`), `MarkedReading` (no 2.0 screen holds it yet; its run holds `SourcesController.reading` through `setReading`, one recognition at a time: the marked pages
  read by `Import/ScanMarkedPages`, put into the working notes' music with the marks by `scan.join` with the project
  file, their bars to check kept (`ScanCrops.keepReview`) and kept as new Notes by `SourcesController.keepRecognised`
  (`sources.notes.recognise`); the job deleted after; stopped with the screen). Tests:
  `MotiffLabTests/ReadingMarksTests`.
