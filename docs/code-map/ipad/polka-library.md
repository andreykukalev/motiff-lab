# Code map: iPad `Workspace/PolkaLibrary/` (the library of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaLibrary`. Version 2.0's library (0041, stage 1; brief 4.1, 6.8.2, 6.8.7; canvas
B-12, B-26, B-58–B-61, B-99, B-139, B-143, P-05), built of the kit ([polka-kit](polka-kit.md)) on the kept layer
(`docs/v20-kept-layer.md`: `LibraryModel`, `LibraryShelf`'s rules, `LibrarySync`, `PieceDetailsFile`, `RecordingPiece`,
`PhotoPiece`, `StarterPieces`, `ViewStates`) and music-core's `project.card` (docs/facade-contract.md). Since the cutover it is the app's root.

## Files

- `PolkaLibraryRoot.swift`: `PolkaLibraryRoot` (the app's root, `Workspace/MotiffLabApp.swift`), the one owner of the library's state (`LibraryModel`, `LibrarySync`, `PolkaLibraryAdding`,
  `PolkaLibraryBrowser`, `PolkaLibraryFacts`), which also hosts the dialogs of a recording that comes from outside over
  whichever screen is on and hands the piece screen the recording to open on ([polka-intake](polka-intake.md)), and the readings of PDFs' notes, which go on while their pieces are left (`PdfNotesReadings`, [polka-piece](polka-piece.md)): the launch (the piece opened last; `mayOpen` says of a line whether it is worth opening), the piece screen
  while a piece is open (the notes', [polka-piece](polka-piece.md), or for a piece that is only its recording the recording's, [polka-recording](polka-recording.md), for one that is only a PDF `PolkaPdfScreen`), the sync passes, «Загрузить сохранённые онлайн», the deleting
  here and online (`LibrarySync.deleteHereAndOnline`, one pass for several pieces), and «Сведения о пьесе» of the
  piece on the screen: the library's dialog over it (the details set on the open piece, `PieceDetailsFile.save(open:)`)
  and its deleting (`deleteOpen`: the piece discarded first, `PieceFileKeeper.discard`, so no save writes its file back;
  its screen leaves once the file has gone, or says that it would not go); under `-ml-screens` it runs
  `ScreensHook.start()` first (the walk's reset and copies, [`../ipad.md`](../ipad.md)).
- `PolkaLibraryList.swift`: `PolkaLibraryList`, pure: the pieces a query finds (`LibraryShelf.apply`, its search rules)
  in groups by letter or composer from `LibraryShelf.groupsFrom` (20) pieces found, fewer in one list without a header
  (`.all`), by date opened at any count; the index's letters (`index`, composers' initials when grouped by composer) and
  the one current for the headers in view (`indexLetter(shown:)`); the count without the filters (B-143), `tagged`; the search's words
  (`words`), the fields they were found in (`matchedBy`, «Найдено по названию») and where they stand in a line (`marks`,
  the band of B-59).
- `PolkaLibraryBrowser.swift`: `PolkaLibraryBrowser`: the section shown, the count beside its title (`shownCount`) and whether what is found is told under the row (`tellsFound`), the list made off the main thread for each
  change of the query, the pieces or the selections (the one before cancelled; signpost `library-search`) with how many
  each saved selection finds, the groups folded, the saved selections (save, show, delete) and the pieces ticked with
  «Выбрать» (`chosen`, `tick`, `chosenPieces`), and «Подробно/Кратко» (`look`, kept in `UserDefaults`, key
  `motiff.polka.libraryLook`); the sections write `LibraryModel.query`, the one owner of the search and
  filters.
- `PolkaLibrarySelections.swift`: `PolkaLibrarySelection` (a search and filters by name) and `PolkaLibrarySelections`
  (kept in `UserDefaults` on the iPad; `saving`: one of the same name takes the new ones).
- `PolkaLibraryFacts.swift`: `PolkaPieceCard` (key, whether inferred, meter, tempo, where the musician stopped and the own phrase or part that
  place is exactly, `Phrase`, as `project.card` answers) and `PolkaLibraryFacts`, the cards read as lines come into view, off the main thread, kept
  while the file's date and size are the same, read again for the piece left once its screen has written its file (a
  file asked for during its read is read once more); the starters' read once from their own files.
  `PolkaLibraryCardFacts.swift`: `PolkaLibraryFactsWords` (the card in words: «ля минор · 3/8», an assumed key as
  «≈ ля минор» and said «предположительно», «Ваше место» as `Place`: an own phrase's or part's name in the musician's hand (`placeText`, kit rules 108) or «Фраза 3», «Часть 2а», any other place by the address the card has, «1–8», «4.3–8», a PDF's page, a recording's «3:12 записи» (`ViewStates.recordingPlace`), «ещё не открывали» or «—», «70 % · повтор»; `music`, the key, metre and tempo on one line for «Сведения о пьесе»), `PolkaLibraryMarked` (the words searched for on `band`).
- `PolkaLibraryScreen.swift`: both orientations (the column beside the list, or over it from «Разделы»; the shape is
  measured under the keyboard too, so typing the search never changes it), what the list
  shows (first launch, «Недавние», the pieces, nothing found), the dialogs, opening (a piece without notes is told), the
  notice; signposts `library.first-frame` and `open-piece` (`PolkaSpeed.beginOpening` as a piece with notes or a
  starter opens); the card's layout by width (`narrowScreen`, under `PolkaLibraryMeasure.narrow` the compact card) and
  «Кратко», and the actions of a card's «⋯» (details, playlist, tag, delete through `PolkaLibraryAsking`).
  `PolkaLibraryTop.swift`: title, count and search; under them the row of ovals (`PolkaOvalMenu`, `PolkaOvalStyle`; order,
  filters, `PolkaLibraryLook`, «Выбрать»; in a narrow window the filters and the look behind «Отбор»,
  `PolkaLibraryFiltersPopover`), then the choosing bar or `PolkaLibraryFoundLine`, «N из M. Найдено по …»
  (`PolkaLibraryFoundWords`) with «Сохранить подборку» and «Сбросить всё»; the portrait bar, which has the look (a title with no room beside it stands under it). `PolkaLibrarySections.swift`:
  the column (playlists and «Новый плейлист», tags and «Все теги», «Подборки», «Не пьесы» with «Мои наблюдения»; `PolkaLibraryFoot`, the account's button and «Настройки», AC-03). `PolkaLibraryHeader.swift`: the filters (`PolkaLibraryFilters`; `tagValue`, what the tag's oval says), the order, the tick box (the search field is the shared `PolkaSearchField`, [polka-shared](polka-shared.md)).
- `PolkaLibraryPieces.swift` (lazy list, pinned group headers with letter and count, folding;
  `PolkaLibraryShownGroups`, the headers in view, which only the index observes), `PolkaLibraryIndex.swift` (the letters
  at the edge in every width, thinned with dots to the lines its room holds: `LibraryShelf.indexMarks`; the current
  letter on ink, empty ones `nodata`; adjustable for VoiceOver), `PolkaLibraryCard.swift` (a piece's card, kit
  block 1: `PolkaLibraryCardLayout` wide, narrow or brief; `PolkaLibraryCardFrame`, the white card with its one button
  and a side, shared by the starters; materials and tags, `LibrarySource.onCard`, `polkaIcon`; «Ваше место»; «⋯»,
  `PolkaLibraryMoreButton`), `PolkaLibraryRecent.swift` («Продолжить»: the own phrase beside the title, the bars at the end,
  `PolkaLibraryFactsWords.continuing`; the recent cards with tempo and how it was
  played), `PolkaLibraryEmpty.swift` (nothing found, none yet), `PolkaLibraryStarters.swift` (the pieces the app carries
  as cards with «+ Добавить», the first launch's ways).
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
  `LibraryModel.keepPlaylists`; a starter's edition and licence (`PolkaLibraryEdition`); «Удалить пьесу…».
  `PolkaLibraryNotice.swift`: `PolkaLibraryNotice`, what the library tells by what happened (`What`), in two to four
  words with the rest in the notice's (i) (kit «Весь холст в виде «Лист на пюпитре»»; the words `polkaLibrary.told.*`);
  the screen shows it over the list, the root over an open piece's shelf.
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
  (AC-06, who is signed in; `PolkaWindowStepHeader`; `PolkaAccountAsked`, the API asked until it answers, the settings' page too), `PolkaSignInWindow.swift` (AC-04, AC-05, AC-15, AC-16, AC-18, AC-20: the header, the
  scrolling fields, the main button in view; `PolkaSignInShape`, the pure rule of its width and of what a low room leaves;
  `PolkaNewAccountSide`, the warm half) and `PolkaSignInForm.swift` (the fields over `SignInController`, [account](account.md), and
  what went wrong at its cause: `PolkaSignInForm.field`, `banner`; `PolkaSignInActions`, `PolkaFormField`). Tests:
  `PolkaAccountWindowsTests.swift`, `SignInControllerTests.swift`, the walk `PolkaAccountUITests.swift`.
  `PolkaSettings.swift`: over `PolkaShared/PolkaSettingsSection`, the parts that are done (a new part: a case with its name and icon, and
  its page in `PolkaSettings`), and the sheet: the column beside the page, in portrait behind «Разделы».
  `PolkaSettingsPage`: a page's header and its scrolling content.
  `PolkaAccountPage.swift`: «Учётная запись и тариф» over `Account` and `LibrarySync` (`kept`, `online`, `getAllHere`);
  `PolkaSettingsRow`, `PolkaProblemLine`. `PolkaAccountWords.swift`: its words, pure. `PolkaProfile.swift`: «Имя и фото» over `ProfileController`. `PolkaAccountDeletion.swift`: the deleting step by step (nothing goes
  until what is online was read) and its dialog. The column's row is `PolkaSectionRow`, shared with the library's.
  `PolkaAssistantPage.swift`: «ИИ» (B-98, B-160) over the root's `AssistantConsent` ([assistant](assistant.md)); `PolkaAssistantModelCard.swift`: whose model answers, and the key.
  `PolkaNoteNamesPage.swift`: «Названия нот» (B-135): how notes are named (`PolkaNamingSegments` of `PolkaShared`) and the names in «Падающие ноты».
  `PolkaAboutPage.swift`: «О приложении» (B-138): the build (`BuildInfo`) and the stylus's last stroke (`LastStroke`).
  Tests: `PolkaAccountTests.swift`, `AssistantConsentTests.swift`, `AssistantModelChoiceTests.swift`. What waits for the sign-in tenant: `infra/README.md`, «What the account pages wait for».
- «Метки приёмов» (2.0 PR 8; canvas T-03; brief 4.11.10, 4.11.11, 6.8.2 item 10): `PolkaLibrarySections` has «Места»
  apart from the tags with «Метки приёмов», no number; `PolkaLibraryBrowser.Section.labels`, `label`, `labelOrder`,
  `showLabels`. `PolkaLibraryLabels.swift`: the labels by hand with their places' count (a column; a row where
  narrow), `shown`, and «Переименовать, удалить»; with no label «Меток нет» (`PolkaMissingLine`, centred) and `last`, «Открыть «К Элизе»» of the piece opened last (`LibraryModel.continuing`), nothing else (canvas T-06, kit rules 108). `PolkaLibraryLabelPlaces.swift`: the label's places under their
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
- The words: `polkaLibrary.*` in `Workspace/Words/Workspace.{en,ru}.json`.

## The contract others may rely on

- The search's rules are the kept shelf's alone (`LibraryShelf.apply` over `LibraryEntry.folded`); nothing here
  searches a second way.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder too).

## The state it owns

The root: the library's model, the account's windows (`PolkaAccountWindows`), the assistant's consent, the sync, the adding, the browser, the facts (kept while a piece is open). The browser:
the section, the list, the groups folded, the saved selections (written to `UserDefaults`, key `motiff.polka.selections`)
and the pieces ticked, «Подробно/Кратко» (key `motiff.polka.libraryLook`; both keys removed by the walk's reset, once a launch, with
the assistant's model, its consents and the key, «Отсчёт» and «Мои наблюдения»: `PolkaLibraryRoot.forgotten`, Debug).
The pieces' list: the group headers in view (`PolkaLibraryShownGroups`). The facts: the cards read. The screen: which dialog is open or what it asks, the way picked, the
notice. The query stays
`LibraryModel.query`; the piece open stays `LibraryModel.piece`.

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet; the stage-1 draft's journey `library-sections` in
`tests/ipad/MotiffLabScreens/ScreensUITests.swift` and `PolkaOpeningUITests.swift` («Продолжить») walk it, `SpeedUITests.swift` times opening, searching and scrolling
201 pieces. Tests: `tests/ipad/MotiffLabTests/PolkaLibraryListTests.swift` (the search's rules, the groups, 201 pieces
within a key, groups from 20 pieces, the index and its current letter), `PolkaLibraryRulesTests.swift` (marks,
«Найдено по …», the card and its words, «Ваше место», material words, the look kept, selections, tag edits, the notices' words),
`PolkaLibraryTopTests.swift` (the row of ovals: one line on every board, never past its room),
`PolkaLibraryPlaceTests.swift` («Ваше место» at an own phrase or part, from `tests/contracts/facade-answers/project.card.json`),
`tests/backend/Unit/MotiffLab.MusicCore.Tests/Facade/ProjectCardFacadeTests.cs` (`project.card`),
`tests/ipad/MotiffLabScreens/PolkaLibraryUITests.swift` (the pictures, «Кратко», details through «⋯»), `PolkaPieceUITests.swift`
(Für Elise opened from the first-launch page).
