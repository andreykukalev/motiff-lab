# Code map: iPad `Workspace/`, the score's controller

- `PhrasePlace.swift`: `PhrasePlace`, the musician's phrase or one of its parts as a place: its ticks, number («3б»),
  name, bars, the block's title (its name alone, «тема», else «Фраза 2», «Часть 3б») and what VoiceOver says; `PiecePhrases.place(selected:)`
  (a selection that is exactly a phrase or a part), `place(phrase:part:)`, `place(at:)`.
- `LabelSignsModel.swift` (2.0 PR 8): `ScoreLabelMark` and `LabelSignsModel`, a type of its own that
  `ScoreController` holds as `labelSigns` and serves through `LabelSignsScore` (the page, the piece): the signs of
  the labelled places given to the page (`show`, `draw`, the page's `labelMarks`), drawn again after each layout
  (`ScoreRender`), none on a view only shown; where the page drew them (`spots`, the page's `labelSpots`) and a sign's
  tap (the page's `labelMark`) told to the piece's screen (`signTapped`); a place led elsewhere (`moved`, the page's `labelMoved`) and the one «Перенести» asks for (`ask`, `moving`, `put`); all taken by `took(_:)`, handed on by
  `ScoreController.markEvent`.
- `PhraseSignsModel.swift` (the musician's own phrases on the sheet, 0043): `PhraseSignsModel`, a type of its own that
  `ScoreController` holds as `phraseSigns` and serves through `PhraseSignsScore` (the page, the piece, the selection
  with the phrases, the words, `select`, `showSelection`); the phrases themselves stay `SelectionModel`'s. It owns
  `tool` (whether the pencil's boundary tool is on, drawn again as it changes) and `barBeats` (`setBarBeats`); `marks`
  (what the page's `phraseMarks` draws: each phrase's number, ticks, name, parts and the label VoiceOver reads; `end`,
  where the piece ends, the boundary tool's last stop; with `tool` the bars with their beats (`numberedBars`) and the boundary's words; none on
  a view only shown, `OpenPiece.shownOnly`), `draw`; `tapped(_:)` (the page's `phraseMark`,
  `partMark`, `placeMark` (the name of any other place), `phraseBoundary`, `phraseMoved`, handed on by `ScoreController.markEvent`), `pickPhrase`, `pickPart`
  and `pick(_:)` (a tap on a number or a letter: the phrase or the part as the place, a replace with «Вернуть»),
  `selectWholePhrase`; the edits through `SelectionModel` (`phrases.edit`): `editBoundary` (tells `boundaryEdited`
  what was before), `startPhrase`, `editPhrases` and `stepPhraseEdit` (Undo and Redo of an edit, both say whether
  they did it).
- `PhraseBoundaryEdit.swift`: `PhraseBoundaryEdit`, the tool's set, remove and move as `phrases.edit` requests.
- `ScorePractice.swift` (v1.2 i-4): `playSelection`, the selection just made played looped (Цикл on) or once, which
  `loopPlace` uses.
- `ScoreColouring.swift` (v0.10 d-5, finding 31): `ScoreController`'s part of the stylus' fill of bars (`PenScore`'s
  `fillBars`, `recolour`): the change `Marks/HighlightPaint` works out, sent to
  music-core as `highlight.remove` (ids found by value) and `highlight.add`, drawn at its last call and answered to the
  pen for its history; `recolour` sends a step's change again for the Pen's Undo and Redo (v1.4 i-5).
- `ScoreRest.swift` (1.35): `ScoreRest`, the page while its piece is out of sight and as it comes back: a picture of it and where it stands,
  kept 1 s after the piece went (`goesAside`), the page emptied (`sleep`; its process ended by iPadOS counts so) and drawn again under the
  picture at that place and zoom (`comesBack`, `standsAsLeft`, called by `render`); a piece made ready opens under `FirstSheets`' picture until
  it stands where it was left (`opens`, `arrived`). Drawn by `PolkaPieceNotes`.
- `ScoreController.swift` (574 lines since v1.6 i-10b): the root's own state (the piece, the pages in view, the playhead
  away, the problem and notice lines, `rendered`, the stored values the parts below read), the web view and its
  `MessageRelay`, `away` (the piece's whole screen is out of sight: as if `cover`ed) and `rest`, `show`,
  what the page reports (`handle`: the selection's events and
  the marks tapped), the notes engraved again (`setPieceTempo`, `notesDidChange`, `engraveScore`) and drawing Check's
  flags (`drawChecks`). The models: [`selection.md`](selection.md), [`playback.md`](playback.md), [`sources.md`](sources.md)
  (`SourcesModel`, through `SourcesScore`, v1.6 i-10), [`ink.md`](ink.md) (`PenModel`, through `PenScore`),
  [`marks.md`](marks.md) (`MarksModel`, through `MarksScore`, v1.6 i-10b; `CheckModel`, through `CheckScore`, v1.6 i-8);
  `FocusModel` (what plays for the selection).
- v1.6 i-10, the root's parts by concern (each touches only the page and the models it names): `ScoreSelecting.swift`
  (selecting by a span, beats or bars, clearing, the band drawn, the beat lines sent, `showSpan`, `askLabel`,
  `bookmarkTitle`, the selection's Undo and Redo, `selectPassage`); `ScoreMarks.swift` (the root's side of `MarksScore`
  since v1.6 i-10b: Check's drawer, the versions drawn, and `changeMarks`, `applyLayers` for `PenScore` and
  `CheckScore`); `ScoreInput.swift` (`applyInput`,
  `penTurned`, the mode sent, the handles on screen); `ScoreStylus.swift` (`ScoreController.stylus`, a type of its own: whether
  the notes are open for writing, `opens`, looked at again by `look`; the strokes and the eraser in the page's pixels, a press of
  a sign, the live style; the hand beside the stylus, `hand`; the steps: `back`, `forward`, `showStep`, the journal opened; tests: `ScoreStylusTests`); `SheetStylus.swift` (what the stylus does on both sheets, the notes and a PDF: the steps, the Pencil's gestures, the hand), `PdfStylus.swift` and `PdfPen.swift` (it and the pen on
  a PDF's pages, with their own steps; tests: `PdfStylusTests`); `StylusSide.swift` (`side`: the side the sign, the steps and the palette
  keep; `StylusSideTests`); `PencilPanel.swift` (`panel`: whether the pencil's panel is open, what a touch of the paper takes away, the pencil unused put away, «Стилус сразу пишет»; drawn by `PolkaPiece/PolkaPencilHand`; `PencilPanelTests`);
  `StylusLead.swift` (`ScoreStylus.lead`: the fill, a new place, an edge's ring or a label's word led in place of a stroke, by the page's `lead`) and
  `PlaceRings.swift` (`ScoreStylus.rings`: when the rings show; the one writer of `ScoreController.placeHandles`); tests: `StylusLeadTests`;
  `StylusPalette.swift` (`ScoreStylus.palette`: the palette at the tip, what opens and closes it, what its arcs hold and do to the pen; its «Заметка» is `ScoreStylus.note`),
  `PaletteArc.swift` (where its arcs stand, pure) and `StylusHint.swift` (`ScoreStylus.hint`: the one hint of it), drawn by
  `PolkaPiece/PolkaStylusPalette` and `PolkaStylusWords`; the hand chosen in «Настройки» is `Platform/WritingHand`; tests: `StylusPaletteTests`, `ScorePaletteTests`, `PaletteArcTests`;
  `PalmTouches.swift` (`ScoreStylus.palm`: every event of the page asks it first, `takes`; the place a touch chose and the sheet it moved, put back
  should it be the palm's);
  `ScoreTouches.swift` (wires the two fingers' double tap and `Platform/SheetTouch`, whose touches the page is told of, `touched`;
  `WKWebView.pagePoint`, a point in the page's pixels);
  `ScoreRender.swift` (`RenderQueue`, one render at a time; `scheduleRender`, `render`, v1.7 e-6);
  `ScorePageLayout.swift` (room for drawers and the menu, the outline, a page or a tick in view, Insights' rings);
  `ScorePlayheads.swift` (where the player is, the playback position drawn); `ScoreVersions.swift` (the root's side of
  `SourcesScore`: what follows the versions drawn, Check after a version added, a version's bar heard, a marker's way
  to Sources). `BundleSchemeHandler` is Platform's.
- `ScoreScreenViews.swift`: `ScoreController`'s `whenRendered`, `viewPlace`, `showPlace` (where the page is scrolled,
  as a place in the notes), `arrive` (resume, #327).
- `ScoreDoubts.swift` (canvas PD-18, #1133): `ScoreDoubts`, `ScoreController.doubts`: the bars a PDF's reading is unsure of and
  the pages not read at their places (`show`, from `drawChecks`), their words for VoiceOver (`words`), and the piece's PDF
  they open (`reach`, given by `PolkaPdfBeside`; `took`, a touch on the page). Its page side is `page-checks.ts`
  ([score page](../score-page.md)); the strip's marks are `PolkaPiece/PolkaStripDoubts.swift`. Tests: `ScoreDoubtsTests`.
- `ScoreUnreadPages.swift` (v1.5 i-7): a PDF's pages not read and their words (`UnreadPage`, E-scan-1); v1.6 c-14a: from the project file's `unreadPages` when the queue has no item.
- `ScoreMarkedReading.swift` (v1.6 c-14b3, the 1.6 plan's decision 15): «Распознать заново с отметками». `MarkedPages`
  (the notes' pages a mark «что не так» lies on, with their PDF page and bars read badly, none when the notes' pages and
  the PDF's disagree; the working notes' music from the project file `project.save` answers), `MarkedPlan` (what a
  reading reads, found before the press: `MarkedReading.plan`), `MarkedReading` (no 2.0 screen holds it yet; its run holds `SourcesController.reading` through `setReading`, one recognition at a time: the marked pages
  read by `Import/ScanMarkedPages`, put into the working notes' music with the marks by `scan.join` with the project
  file, their bars to check kept (`ScanCrops.keepReview`) and kept as new Notes by `SourcesController.keepRecognised`
  (`sources.notes.recognise`); the job deleted after; stopped with the screen). Tests:
  `MotiffLabTests/ReadingMarksTests`.
