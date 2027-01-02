# Code map: iPad `Workspace/PolkaLibrary/` (the library of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaLibrary`. Version 2.0's library (0041, stage 1; brief 4.1, 6.8.2, 6.8.7; canvas
L2-01…L2-10, IN-42…IN-45, B-26, B-58–B-61, B-99, B-139, B-143), built of the kit ([polka-kit](polka-kit.md)) on the kept layer
(`docs/v20-kept-layer.md`: `LibraryModel`, `LibraryShelf`'s rules, `LibrarySync`, `PieceDetailsFile`, `RecordingPiece`,
`PhotoPiece`, `StarterPieces`, `ViewStates`) and music-core's `project.card` (docs/facade-contract.md). Since the cutover it is the app's root.

## Files

- `PolkaLibraryRoot.swift`: `PolkaLibraryRoot` (the app's root, `Workspace/MotiffLabApp.swift`), the one owner of the library's state (`LibraryModel`, `LibraryStack` ([library](library.md)), `LibrarySync`, `PolkaLibraryAdding`,
  `PolkaLibraryBrowser`, `PolkaLibraryFacts`), which also hosts the dialogs of a recording that comes from outside over
  whichever screen is on and hands the piece screen the recording to open on ([polka-intake](polka-intake.md)), and the readings of PDFs' notes (the browser's `readings`, [polka-piece](polka-piece.md)), and what makes other notes the piece's main ones (`PolkaMainNotes`, there too): the launch (the piece opened last; `PolkaLibraryScreen.mayOpen` says of a line whether it is worth opening), the piece screen
  while a piece is open (the notes', [polka-piece](polka-piece.md), or for a piece that is only its recording the recording's, [polka-recording](polka-recording.md), for one that is only a PDF `PolkaPdfScreen`), the sync passes of the launch and of a piece left (`PolkaSyncPasses.swift`: those of a sign-in, of the app coming back and of the stack changed), «Загрузить сохранённые онлайн», the deleting
  here and online (`LibrarySync.deleteHereAndOnline`, one pass for several pieces), and «Сведения о пьесе» of the
  piece on the screen: the library's dialog over it (the details set on the open piece, `PieceDetailsFile.save(open:)`)
  and its deleting (`deleteOpen`: the piece discarded first, `PieceFileKeeper.discard`, so no save writes its file back;
  its screen leaves once the file has gone, or says that it would not go); under `-ml-screens` it runs
  `ScreensHook.start()` first (the walk's reset and copies, [`../ipad.md`](../ipad.md)).
- The list under a piece's title (part 11; SP-01, SP-02, SP-06), over the stack's data (`LibraryStack`, [library](library.md)): `PolkaStackList.swift`: `PolkaStackList`, what the root puts under
  `polkaPieceList`: the heading, the stack's rows on a card, the search (`LibrarySearch`) and every other piece (`others`); `PolkaStackParts.swift`: its layout, in which `PolkaStackRoom` says how they share the height. `PolkaStackRow.swift`: `PolkaStackSign`, the
  sign that puts a piece on the stack or takes it off, for every list of pieces, and the row; `PolkaStackRows.swift`: the rows with their grips; `PolkaStackFlight.swift`: the piece on its way between the two lists
  (`polkaStackLanding` of a row, `polkaStackFlight` of the list). `PolkaStackTools.swift`: «•••» and «Очистить» with its way back, here and in the library; `PolkaStackPlaylists.swift`: what «•••» holds, saving and
  taking from a playlist. `PolkaAnotherPiece.swift`: the one way to open another piece from a piece's screen (a row here, a place of a label) and what is told when it does not open. Tests: `PolkaStackListTests`; walk: `MotiffLabScreens/PolkaStackUITests`, this list and the section below.
- The stack in the library (part 11; SP-03, SP-04, B-100): `PolkaLibraryStackSection.swift`, the section «Стопка», its rows `PolkaLibraryRow`s with a sign and a grip (`sign`, `end`), and `PolkaLibraryStackTools`,
  the same «•••» and «Очистить» in the library's heading; `PolkaLibraryToStack.swift`: `PolkaLibraryToStack`, what the library does to the stack and tells of it (`PolkaLibraryStackNews`): the sign of any
  row, the pieces ticked, a playlist; `PolkaLibraryMakeStack.swift`: «Сделать стопкой» beside «+ Добавить» and the choice under the heading (`PolkaLibraryStackChoice`). `PolkaStackAsked` (`PolkaSyncPasses.swift`): the stack
  online is asked for as either opens. `PolkaLibraryTelling.swift`: the screen's notice, its time and its way back (labels, the stack). Tests: `PolkaLibraryStackTests`.
- `PolkaHeardNotes.swift` (#1156): `PolkaHeardNotes`, the keeper's: the notes heard in a recording, or in a stretch of it, kept in the open piece; its first notes open it again.
- `PolkaMaterialsKeeper.swift` (#1435): `PolkaMaterialsKeeper`, the root's, what changes the materials of the open piece (names, the list of sources, a recording or notes removed and brought
  back, a PDF added), one owner of its question (`asking`), its notice (`told`) and the last thing removed; a change that gives the piece its main notes or takes them away opens it again
  (`PolkaPiece/PolkaPieceReopening.swift`: the one way the open piece opens again from its file, for the reading of its PDF and other main notes too, one opening after another, nothing written
  meanwhile; tests: `PolkaPieceReopeningTests`). `PolkaMaterialsHost`: its dialogs over whichever screen is on. `PolkaRemoveNotesDialog.swift`: «Удалить ноты и оставить PDF?» (IN-17), what stays and what goes.
- `PolkaLibraryList.swift`: `PolkaLibraryList`, pure: the pieces a query finds (`LibraryShelf.apply`, its search rules)
  by title in one sheet (`.all`), by composer in groups from `LibraryShelf.groupsFrom` (20) pieces found, by date opened at any count, a playlist's pieces in its own order until another is chosen (`LibraryQuery.order`), what a search finds in one sheet
  by `LibrarySearch.ranked`, and the pieces opened last (`recent`); the index's letters (`index`, composers' initials when sorted by composer; the other alphabet one line, `LibraryShelf.indexLine`) and
  the one current for the piece at the top (`indexLetter(top:)`, `SteppedLetter`); the count without the filters (B-143), `tagged`; the search's words
  (`words`), the fields they were found in (`matchedBy`, «Найдено по названию») and where they stand in a line (`marks`,
  the band of B-59).
- `PolkaLibraryBrowser.swift`: `PolkaLibraryBrowser`: the section shown, the count beside its title (`shownCount`) and whether what is found is told under the row (`tellsFound`), the first piece found for Enter (`firstFound`), the list made off the main thread for each
  change of the query, the pieces or the selections (the one before cancelled; signpost `library-search`) with how many
  each saved selection finds, the piece opened last (`open`), the saved selections (save, show, delete) and the pieces ticked with
  «Выбрать» (`chosen`, `tick`, `chosenPieces`); the sections write `LibraryModel.query`, the one owner of the search and
  filters.
- `PolkaLibrarySelections.swift`: `PolkaLibrarySelection` (a search and filters by name) and `PolkaLibrarySelections`
  (kept in `UserDefaults` on the iPad; `saving`: one of the same name takes the new ones).
- `Workspace/PdfChecks.swift` (#1428): `PdfChecks`, the PDFs without notes checked one at a time in the background for what
  the iPad would read of them (`PdfReader` without music, page by page; the pieces just added, the rows in view, the
  rest), the one writer of its `marks` (`PdfMarks`); `PdfCheckFile`, where the checks are kept by the PDF's content
  (Application Support, `PdfChecks.json`). Made by the browser (`checks`), which lists again as a check comes; set at
  rest by the root (`PolkaPdfChecksHost`) while a piece is on the screen or being opened. `PolkaLibraryMaterial.swift`: the plate
  «Материалы» and its list (`PolkaLibraryMaterialList`, in «Отбор» too), a material's sign, the words beside the composer (`PolkaLibraryPdfWords`) and that host. «Распознать ноты» asks the same checks
  (`result(of:)`, `check(_:open:)`), and a reading that ended otherwise corrects them (`keep`).
- `PolkaLibraryReading.swift` (#1429, L2-09): `PolkaLibraryReading`, pure: what a row says of the reading of its PDF's notes
  (of pages with the scan server «Распознаётся · 33 %») and what its button offers; `PolkaLibraryReadButton`, «Прочитать ноты» or «Отменить», in the list «iPad прочитает ноты» alone
  (`PolkaLibraryBrowser.offersReading`), whose pieces keep their places until it is chosen anew (`stays`). The readings are the
  browser's `readings` (`PdfNotesReadings`, [polka-piece](polka-piece.md)).
- `PolkaLibraryFacts.swift`: `PolkaPieceCard` (key, whether inferred, meter, tempo, where the musician stopped and the own phrase or part that
  place is exactly, `Phrase`, as `project.card` answers) and `PolkaLibraryFacts`, the cards read as lines come into view, off the main thread, kept
  while the file's date and size are the same, read again for the piece left once its screen has written its file (a
  file asked for during its read is read once more).
  `PolkaLibraryCardFacts.swift`: `PolkaLibraryFactsWords` («Место» as `Place`: an own phrase's or part's name in the musician's hand (`placeText`) or «Фраза 3», «Часть 2а», any other place by its bars, «т. 1–8», a PDF's page, a recording's «3:12» (`ViewStates.recordingPlace`), or nothing; `music`, the key, metre and tempo on one line for «Сведения о пьесе»), `PolkaLibraryMarked` (the words searched for on `band`).
- `PolkaLibraryScreen.swift`: both orientations (the column beside the list, or over it from «Разделы»; the shape is
  measured under the keyboard too, so typing the search never changes it), what the list
  shows (first launch, «Недавние», the pieces, nothing found), the dialogs, opening (a piece without notes is told), the
  notice; signposts `library.first-frame` and `open-piece` (`PolkaSpeed.beginOpening` as a piece with notes or a
  starter opens); whether the rows are compact (the list under `PolkaLibraryMeasure.narrow`, `narrowList`, and at the accessibility sizes), the strip at the foot, and the actions of a row's «⋯» (details, playlist, tag, delete through `PolkaLibraryAsking`).
  `PolkaLibraryTop.swift`: title, count, search and the section's main action (`PolkaLibraryMainButton`: «+ Добавить», at a playlist also «Сделать стопкой», neither in «Стопка»); where the column has no room «Разделы» and the tabs (`PolkaLibraryTabs`); the row of plates (`PolkaOvalMenu`, `PolkaOvalStyle`; order, filters, «Выбрать»;
  in a narrow window the filters behind «Отбор», `PolkaLibraryFiltersPopover.swift`), then the choosing bar or `PolkaLibraryFoundLine`, «N из M. Найдено по …», «N из M, проверено K»
  (`PolkaLibraryFoundWords`) with «Сохранить отбор» and «Сбросить». `PolkaLibrarySections.swift`:
  the column («Недавние», «Стопка», «Все пьесы», «Классика»; the playlists; «Теги и отборы» with «Метки приёмов» the last; «Мои наблюдения»; `PolkaLibraryFoot`, the account's button and «Настройки», AC-03). `PolkaLibraryHeader.swift`: the filters (`PolkaLibraryFilters`), the order, the tick box (the search field is the shared `PolkaSearchField`, [polka-shared](polka-shared.md)).
- `PolkaLibraryPieces.swift`: the lazy list, a sheet a group; `PolkaLibraryListTop`, the piece at the top, which only the
  index observes.
  `PolkaLibraryIndex.swift`: the letters there are, thinned with dots to the lines its room holds
  (`LibraryShelf.indexMarks`), adjustable for VoiceOver. `PolkaLibraryRow.swift`: a piece's row (columns, or compact);
  `PolkaLibraryRowFrame`, the row on its sheet with its one button and a side, shared by the starters;
  `PolkaLibraryMaterials` (five places, `LibraryMaterial.signs`), `PolkaLibraryPlace`, `PolkaLibraryColumnHeads`, «⋯»
  (`PolkaLibraryMore.swift`: `PolkaLibraryMoreButton`, `PolkaLibraryMoreItems`), `LibrarySource.cardWords` for VoiceOver.
- `PolkaLibraryOpenBar.swift`: the strip of the piece opened last, always there with its way back, «Открыта» or «Звучит» with its pause, or a take's plaque. The screen of the
  piece left stays under the library (`behind`), whatever it is, and what sounds or is recorded goes on (`isHeard`):
  `PolkaShared/PolkaLibrarySound.swift`, owned by the root; a piece's screen hands it its session (`PolkaSoundsUnderLibrary`,
  `PolkaLibrarySounding`). What writes that piece's file while it sounds goes through the open piece or closes it first
  (`LibraryModel.closeInUse`).
- `PolkaOpenPieces.swift` (1.35, brief part 11): `PolkaOpenPieces`, the root's, tells the library (`HeldPieces`, [library](library.md)), the
  stack, the sound and `PiecesAhead` ([workspace-screen](workspace-screen.md)) of one another: `leave` (out to the library), a piece fallen
  silent there (and it makes `sight`, `PolkaSightInTurn` of [polka-shared](polka-shared.md), with which pieces have pages to read), one closed because its file is another by now or it left the stack 10 s ago, memory given back. `PolkaOpenScreens`: the
  screens of all the pieces open, each the same view whether shown or aside.
- `PolkaLibraryEmpty.swift` (nothing found, none yet), `PolkaLibraryStarters.swift` (the pieces the app carries as rows:
  «Классика», the first launch, under a small library; the first launch's ways).
- «Мои наблюдения» (B-155, brief 4.14.9, assistant step A6; docs/observations-file.md): `PolkaLibraryObservationsModel.swift`,
  the section's one state (the last answer of `Platform/ObservationsRecord`, what is being written, the entry «Вернуть»
  puts back, its notice `told`), owned by `PolkaLibraryObservationsHost` round the library's screen;
  `PolkaLibraryObservations.swift`: the list, its rows (the whole row opens «⋯», `PolkaLibraryMoreItems`), the empty
  state (`PolkaMissingLine`), `day`, the host with the dialog and the notice; `PolkaLibraryObservationDialog.swift`: the
  one field, typed or dictated (`Assistant/Dictation`, on the device only); `PolkaLibraryObservationDraft.swift`: its words
  left unsaved, kept on this iPad until saved or dropped (E-observations-8). Shown by `PolkaLibraryBrowser.Section.observations`;
  `listsPieces` says whether the search, the filters and the count stand over the list.
- `PolkaLibraryAdd.swift`: `PolkaLibraryWay` (notes, PDF, photos of pages, recording, and the sound of a video, which
  opens the system's picker of «Фото», not Files: [polka-intake](polka-intake.md)); `offered`, the ways «Добавить пьесу» lists: no photos of pages until notes are read from them; one file added opens on its screen, `PolkaLibraryAdding` (files
  added one by one through the kept paths, the pictures picked as one piece of pages, what made no piece and why; a
  recording's file is a sound's alone and a protected one is refused first, `RecordingIntake.isProtected`),
  «Добавить пьесу» (B-26; `PolkaLibraryWayRow`, and in the test build alone the row of «Добавить по ссылке»);
  «Добавлены не все файлы» (B-139) is the shared `PolkaNotAddedDialog`.
- `PolkaLibraryDetails.swift`: «Сведения о пьесе» (B-61; with the piece's key, metre and tempo as its card says them, read only, since they left the piece screen's top bar, Andrei's answer 7 of 21.12), saved by `PieceDetailsFile.save` and
  `LibraryModel.keepPlaylists`; a starter's edition and licence (`PolkaLibraryEdition.swift`); «Удалить пьесу…».
  `PolkaLibraryTagsField.swift`: `PolkaLibraryTagsField`, a piece's tags as chips and one typed, and `PolkaLibrarySuggestions`,
  the lines offered under a field («Поставить тег» and «Добавить в плейлист» have them too).
  `PolkaLibraryNotice.swift`: `PolkaLibraryNotice`, what the library tells by what happened (`What`), in one
  line (`told`; the words `polkaLibrary.told.*`); the screen shows it on a band at the list's foot (`polkaMessageBand`), the root on an open
  piece's line.
  `PolkaLibraryAsk.swift`: a confirmation (`PolkaLibraryConfirm`). The dialog's frame, its buttons and a name asked
  for are the shared `PolkaDialog`, `PolkaDialogButtons` and `PolkaNameDialog` ([polka-shared](polka-shared.md)).
- `PolkaLibraryAsking.swift`: `PolkaLibraryAsking` (what the screen asks) and its dialog, which acts on the answer.
  `PolkaLibraryDeleting.swift`: `PolkaLibraryDeletion`, what goes with the pieces deleted, said whole (their
  conversations with the assistant by number, none not shown; B-141), and its dialog, which counts them first.
  `PolkaLibraryChoosing.swift`: the choosing bar, «Поставить тег» and «Добавить в плейлист» for the pieces ticked.
  `PolkaLibraryTagsDialog.swift`: «Все теги» (rename, merge, delete). It wraps
  `PolkaLibraryNamesDialog`, the library's names of one kind renamed and deleted in one place (the labels' too). `PolkaLibraryTagEdits.swift`:
  `PolkaLibraryTagEdit`, the tags of several pieces put on, renamed or taken off, written by `PieceDetailsFile.save`.
- «Настройки» (assistant step A4; canvas B-97, B-156, B-161), opened by
  `PolkaAccountWindows.openSettings` ([polka-shared](polka-shared.md)) and laid over every screen by `PolkaAccountWindowsHost`,
  as are the small windows of the account over them (brief 4.1.20; kit rules, «Вход и учётная запись»): `PolkaAccountWindow.swift`
  (AC-06, who is signed in; `PolkaWindowStepHeader`, the title with the way back in words under it; `PolkaAccountAsked`, the API asked until it answers, the settings' page too), `PolkaSignInWindow.swift` (AC-04, AC-05, AC-15, AC-16, AC-18, AC-20: the header, the
  scrolling fields, the main button in view; `PolkaSignInShape`, the pure rule of its width and of what a low room leaves;
  `PolkaNewAccountSide`, the warm half) and `PolkaSignInForm.swift` (the fields over `SignInController`, [account](account.md), and
  what went wrong at its cause: `PolkaSignInForm.field`, `banner`; `isFramed`, what stands in the frame; `place`, the field it is said under; the words of a `NewPasswordLack`; `PolkaSignInActions`). Tests:
  `PolkaAccountWindowsTests.swift`, `SignInControllerTests.swift`, `NewPasswordLackTests.swift`, the walk `PolkaAccountUITests.swift`.
  `PolkaSettings.swift`: over `PolkaShared/PolkaSettingsSection`, the parts that are done (a new part: a case with its name and icon, and
  its page in `PolkaSettings`), and the sheet: the column beside the page, in portrait behind «Разделы». `PolkaWritingHandPage.swift`: «Рука», which hand writes (`Platform/WritingHand`) and the hand's size for the fingering hints (`Platform/FingeringAnswer`, `HandSize`).
  `PolkaSettingsPage`: a page's header and its scrolling content.
  `PolkaAccountPage.swift`: «Учётная запись и тариф» over `Account` and `LibrarySync` (`kept`, `online`, `getAllHere`);
  `PolkaSettingsRow`, and `polkaSettingsCell`, the room round a row on a white sheet of rows. `PolkaAccountWords.swift`: its words, pure. `PolkaProfile.swift`: «Имя и фото» over `ProfileController`. `PolkaAccountDeletion.swift`: the deleting step by step (nothing goes
  until what is online was read) and its dialog. The column's row is `PolkaSectionRow`, shared with the library's.
  `PolkaAssistantPage.swift`: «ИИ» (B-98, B-160) over the root's `AssistantConsent` ([assistant](assistant.md)); `PolkaAssistantModelCard.swift`: whose model answers, and the key.
  `PolkaNoteNamesPage.swift`: «Названия нот» (B-135): how notes are named (`PolkaNamingSegments` of `PolkaShared`) and the names in «Падающие ноты».
  `PolkaAppearancePage.swift`: «Оформление» (B-133) over `DeviceSettings.appearance`. `PolkaReadingPage.swift`: «Чтение нот» (B-96): the page after the
  playing, and what `MarksModel` shows in every piece (`Shown`: each switch and its `layers.*` settings); only rows the app reads.
  `PolkaAboutPage.swift`: «О приложении» (B-138): the icon and the build (`BuildInfo`), what the app is built on and the stylus's last
  stroke (`LastStroke`). `PolkaCredits.swift`, `PolkaCredits.json`: the works the app carries and the scan server runs, each with its authors, licence and page
  (a new one is added to the JSON), and their rows, which open in place.
  Tests: `PolkaAccountTests.swift`, `AssistantConsentTests.swift`, `AssistantModelChoiceTests.swift`. What waits for the sign-in tenant: `infra/README.md`, «What the account pages wait for».
- «Метки приёмов» (2.0 PR 8; canvas T-03; brief 4.11.10, 4.11.11, 6.8.2 item 10): `PolkaLibrarySections` has «Места»
  apart from the tags with «Метки приёмов», no number; `PolkaLibraryBrowser.Section.labels`, `label`, `labelOrder`,
  `showLabels`. `PolkaLibraryLabels.swift`: the labels by hand with their places' count (a column; a row where
  narrow), `shown`, and «Переименовать, удалить»; with no label «Меток нет» (`PolkaMissingLine`, centred) and `last`, «Открыть «К Элизе»» of the piece opened last (`LibraryModel.recentItems`), nothing else (canvas T-06, kit rules 108). `PolkaLibraryLabelPlaces.swift`: the label's places under their
  pieces (`groups`), «По пьесам» / «По дате», «Идти по метке с первого места», «Выбрать два места рядом» (`ticking`,
  «Показать рядом»); a row: the phrase's name in pencil, address, when marked, «Черновик» only with a draft, the start
  in notes (`PolkaExcerptStart`, a picture drawn and kept by the view's `PolkaPicturesPage`, which stands behind the list, over `LabelNotes`); a touch opens the piece at the place (`PolkaLabelArrival`, which
  the root hands to the piece's screen: `PolkaLibraryRoot.arriving`, `links(of:)`, `openPlace`).
  `PolkaLibraryLabelsDialog.swift`: `PolkaLibraryLabelAsking` and its dialogs (deleting asks; a rename onto another
  label's name asks, the two become one), `PolkaLibraryLabelEdit.apply` / `undo` (`LabelFiles`, then the library read
  again); told by `PolkaLibraryNotice` `.labelRenamed` / `.labelDeleted` with «Вернуть» (`undo`). Tests:
  `PolkaLabelRulesTests.swift`.
- The accessibility ids the walk and the speed tests find: `ml-library-sections` (the column), `ml-library-list`
  (the pieces' list).
- The words: `polkaLibrary.*` and `polkaStack.*` in `Workspace/Words/PolkaLibrary.{en,ru}.json`.

## The contract others may rely on

- The search's rules are the kept shelf's alone (`LibraryShelf.apply` over `LibraryEntry.folded`); nothing here
  searches a second way.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder too).

## The state it owns

The root: the library's model, the account's windows (`PolkaAccountWindows`), the assistant's consent, the sync, the adding, the browser, the facts (kept while a piece is open). The browser:
the section, the list, the piece opened last, the saved selections (written to `UserDefaults`, key `motiff.polka.selections`)
and the pieces ticked. `PdfChecks`: the checks and their file (the selections' key removed by the walk's reset, once a launch, with
the assistant's model, its consents and the key, «Отсчёт» and «Мои наблюдения»: `PolkaLibraryRoot.forgotten`, Debug).
The pieces' list: the piece at its top (`PolkaLibraryListTop`). The root's `PolkaLibrarySound`: the piece that sounds under the library. The facts: the cards read. The screen: which dialog is open or what it asks, the way picked;
its notice is `PolkaLibraryTelling`'s. The query stays
`LibraryModel.query`; the piece open stays `LibraryModel.piece`.

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet; the stage-1 draft's journey `library-sections` in
`tests/ipad/MotiffLabScreens/ScreensUITests.swift` and `PolkaOpeningUITests.swift` walk it, `SpeedUITests.swift` times opening, searching and scrolling
201 pieces. Tests: `tests/ipad/MotiffLabTests/PolkaLibraryListTests.swift` (the search's rules, the groups, 201 pieces
within a key, groups from 20 pieces, the index and its current letter), `PolkaLibraryRulesTests.swift` (marks,
«Найдено по …», the card and its words, «Место», the materials' places, «Классика» by composer, selections, tag edits, the notices' words),
`PolkaLibraryTopTests.swift` (the row of plates: one line on every board, never past its room; a row's height), `PolkaLibrarySoundTests.swift` (the sound that goes on), `PdfChecksTests.swift` (the checks of the PDFs, their words, «Материалы»),
`PolkaLibraryFiltersTests.swift` (the filters together, a saved one finding a piece added later),
`PolkaLibraryPlaceTests.swift` («Место» at an own phrase or part, from `tests/contracts/facade-answers/project.card.json`),
`tests/backend/Unit/MotiffLab.MusicCore.Tests/Facade/ProjectCardFacadeTests.cs` (`project.card`),
`tests/ipad/MotiffLabScreens/PolkaLibraryUITests.swift` (the pictures, details through «⋯»), `PolkaPieceUITests.swift`
(Für Elise opened from the first-launch page).
