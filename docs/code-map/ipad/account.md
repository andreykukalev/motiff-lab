# Code map: iPad `Account/`

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `AboutPanel`, `AccountPanel`, `Licences`, `ProblemReport`, `ProfileEditor` (`.swift`) are gone with it. What is
said of them is history; the kept files' entries stand. The account's page of 2.0 is `PolkaAccountPage`
([polka-library](polka-library.md)).

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Account`. `Account.json` (both environments'
servers) stays at the top of `src/ipad/App/MotiffLab`, where `src/ipad/build-version.sh` sets its "Default".

## Files

`About`, `AboutPanel`, `Account`, `AccountPanel`, `AccountWords`, `ApiAddress`, `CloudSync`, `EnvironmentPanel`, `Environments`, `FeedbackAddress`, `FeedbackDraft`, `FeedbackFacts`, `FeedbackForm`, `FeedbackMessage`, `FeedbackOutbox`, `FeedbackPicture`, `FeedbackSender`, `FeedbackStore`, `LastAnswers`, `Licences`,
`NativeSignIn`, `NewPasswordLack`, `OnlineEdits`, `OnlineProjects`, `OnlineShelf`, `PlanTold`, `PlaylistsSync`, `ProblemReport`, `ProfileController`, `ProfileEditor`, `SignInController`, `SignInName`, `SignInService`, `SyncConflict`, `SyncRecords`,
`TestLibrary`, `TestLibraryPanel` (`.swift`).

- `SignInService.swift` (2.0): the sign-in service as the app's own forms ask it (`SignInService`: start signing in, a new
  account or a new password, then the code and the password), `SignInAnswer`, `SignInProblem`. `NativeSignIn.swift`: the
  service on MSAL's native authentication, server-driven (V2): `SignInListener` makes MSAL's callbacks one value, `Account.adopt`
  gets the account; made for the account by `NativeSignIn(account:)`. It needs the tenant's setting that
  `infra/azure/ipad.ps1` turns on. `SignInController.swift`: the forms' state (which one, what is typed, the step under way, the
  problem, `offline`; `isUntouched`), no MSAL, tested by `SignInControllerTests`; the main button's `press` and `passwordLeft` check a new
  password by `NewPasswordLack.swift` (AC-26: what it lacks of the rule; a help, the service decides) before the step, `go`. No password is kept, logged or put in an answer.
- `Account.swift`: MSAL sign-in (`signIn`, only for `Recognition.signInAgainThenResume`: the tenant's hosted page: email and password since v1.8 с-5, set in the tenant by
  `infra/azure/password-signin.ps1`; the authority names no flow, so nothing here changes with it), `apiRequest(path)` (the API with the player's token), plan and Pro features, the
  profile (`PlayerProfile`, `saveProfile`), `deleteOnlineData` («Удалить учётную запись»: DELETE /me, then sign
  out, answering an `OnlineDeletion`; the rule itself in the static `deleteOnlineData(_:signOut:)`; the files and sync
  records here stay, E-settings-5; the user in the sign-in tenant stays too, `infra/README.md`). `tokenUpdatingSignIn(_:)` answers an `AccessToken` (`Platform/AccessToken.swift`: a
  token, signed out, «sign in again», no connection, unavailable, from MSAL's error, v1.8 с-1) and keeps
  `signInExpired`, which `SignInAgainLine` (in `AccountPanel.swift`) shows as «Войдите снова» with «Войти» in Settings,
  the PDF's read panel and the recognition's lines; `restore` finds the account by the identifier kept at sign-in
  (`accountKey`) and runs again from `refreshIfMissing` while nobody is signed in.

- `PlanTold.swift`: what `Account` says of the plan: the last answer kept, then the API's now, whether it is asked and failed.
  `LastAnswers.swift`: the API's last answer about the plan and the number of pieces online, kept per account and environment
  for the first look after a start (#1389), and gone with a sign-out; `Account.lastAnswers`. Tests: `LastAnswersTests`.
- `SignInName.swift`: the name and the email to show, from the ID token's claims and what MSAL keeps (`Account.shownName`,
  `Account.email`).

### Sync (version 0.2; v1.6 c-17b)

- `CloudSync.swift`: one pass (`run`), which first copies aside the files an earlier build wrote
  (`EarlierCopies.keepAll`), music-core deciding each step (`project.sync`); the files `inUse` (the piece on
  screen and the one being opened, asked as the pass reaches each piece) are left as they are, also by `join`. `SyncRecords` (per environment,
  `sync.json` / `sync-test.json`): the ETag, save time and hash last seen, `deletedHere`. `SyncBases` (`SyncBases.swift`): the copy last
  sent or fetched per piece (`sync-bases/`, `sync-test-bases/`; a piece synced before c-17b gets one while neither side
  changed it, `seedBase`), sent as `project.resolve`'s "base" with "sendsFile": `keep` writes the previous copy, then
  "file" (the copy goes again when "file" cannot be written, E-sync-3); "file" goes online itself when "upload" is true
  (If-Match the fetched ETag), and on the next pass when the merge failed its self-check (E-sync-7). A first upload has
  no If-Match (create only; 412 → resolved next pass). `markDeletedHere` (the library's Delete) and `join` (a copy that
  joined another) mark a piece → "deleteOnline" → DELETE with If-Match (204/404 drop the record and base, 412 keeps
  them); `offered` leaves the marked out of «Нет на этом iPad» (E-sync-2). A later build's copy here
  (`PieceSummary.readOnly`) is never sent; one online stays the piece and this iPad's waits (`waits`): `WaitingCopies`
  keeps it with its base (`sync-waiting/`, `sync-test-waiting/`), and `settle`, first in a pass, merges it with the file
  here once this build saves that file (E-sync-9). `Outcome.conflicts`: `SyncConflict` (`SyncConflict.swift`), the
  pieces resolved with a conflict, named by kind from the core's "in" for the library's line (E-sync-4); v2.0: a recording's segments (`originals.segments`) and sound (`originals.sound`) are kinds of their own. A copy
  fetched (downloaded or resolved) that still names an earlier build's `metadata.playlists` puts its piece on them
  first (`PlaylistsRecord.move`, v1.7 p-4 reviews 1-2) and is not taken while they cannot be moved;
  `OnlineProjects.keep` («Получить здесь») moves them too, its file kept as it came.
- `OnlineProjects.swift`: the API's projects (list, fetch with ETag, `upload` with If-Match, `delete(_:ifMatch:)`,
  `deleteEverything` = DELETE /me), the playlists document (`fetchPlaylists` with ETag and Last-Modified,
  `uploadPlaylists`), «Нет на этом iPad» (`OnlineList`, `OnlineShelf`).
- `SyncRecords.swift`: the records, and whose online copy a record is of (`SyncRecord.account`, `PlaylistsSyncRecord.account`, by
  `Account.accountId`) and what it says to another account (`told`, E-sync-8). `OnlineEdits.swift`: the pieces here that
  another device changed online and this iPad did not take, counted before an account is deleted (E-account-9).
- `PlaylistsSync.swift` (v1.7 p-3): the playlists' step, run by `CloudSync.run` after the pieces when the library gives
  `CloudSync.playlists`. `PlaylistsFileStore (Platform since p-4)` is the library's side (p-4's record implements it: `current`, and
  `replace(_:with:)` only over the file it read); `PlaylistsSyncRecord` (`sync-playlists.json`, `sync-test-playlists.json`:
  ETag, base, `deletedOnline`); the step by `project.sync`'s facts, `playlists.resolve` with the base and the pieces'
  `formerIds` (`rekeyed`, only when it merges); a later build's copy online left apart (`Outcome.playlistsNewerOnline`).

### «Написать нам» (0055, behavior.md part 13), the part without a screen

- `FeedbackForm.swift`: the one message being written and what becomes of it (`Phase`), kept while the window is closed; the
  window's `open(from:picture:)`, `close()` (true: a draft was kept), `change`, `choose(picture:)`, `send()`, `startOver()`.
  `FeedbackOutbox.swift`: the messages that wait, and the one way a message goes: written to the iPad, sent, erased; `follow()`
  sends them when the network is back. The server tells a message sent twice by its bytes, so `FeedbackMessage.body` is the same each time.
- `FeedbackDraft.swift` (`FeedbackTopic`, `FeedbackOrigin`: where the form was opened; `message(picture:)`), `FeedbackMessage.swift`
  (the server's format, `tests/contracts/feedback-message.json`, and its limits), `FeedbackAddress.swift` (a slip in the service's
  name, no address), `FeedbackFacts.swift` (build, system, iPad, language; `Platform/DeviceName.swift`), `FeedbackPicture.swift`
  (a JPEG small enough, drawn anew), `FeedbackSender.swift` (no sign-in, no account), `FeedbackStore.swift`
  (`Feedback/` in Application Support: the draft, its picture, `Outbox/`). `ApiAddress.swift`: a path of the API.
  The form's words: `Workspace/PolkaShared/PolkaFeedbackWords.swift`. Tests: `FeedbackDraftTests`, `FeedbackFormTests`, `FeedbackPictureTests`.

### Settings (W2.12, v1.6 i-14)

- The model: the device's settings, `Platform/DeviceSettings.swift` ([`platform.md`](platform.md)), which eight folders
  read; the account's state stays `Account`'s.
- `ProfileController.swift`: the profile being edited, from the account's profile: the name (cut at `longestName`, none
  when only spaces), the photo (`choosePhoto`: its middle square; the latest choice or removal wins, E-settings-3) and
  `save` (one at a time, E-settings-2; then `kept`, else `message`; the next is edited from it). `PolkaProfileDialog` shows it; the photo
  picker's selection is cleared after each pick, so the same photo picked again is read again.
- `Environments.swift` (`EnvironmentPanel`, Main | Test), `About.swift` (`BuildInfo`), `AboutPanel.swift` (`AboutPanel`, `TestingSection`), `TestLibrary.swift`:
  the sheet's other panels of this folder. `AboutPanel` holds «Для проверки» (v1.13): what the sheet hands it, shown by a
  long press on the version (id `ml-about-version`, a VoiceOver action too) and hidden by another, kept on this iPad
  (`motiff.about.testing`, written only here, E-settings-9); its part's id `ml-about-testing`. `ProblemReport.swift` (v1.17): «Написать о проблеме» in About (`ProblemReportRow`, id `ml-about-report`): `ProblemReport`,
  the letter (subject «Motiff Lab {version}: проблема», a line for the player's words, then version, commit, iPadOS, the
  model's identifier and the interface's language, nothing else), Mail's letter when the iPad can send mail
  (`MFMailComposeViewController`), else `ProblemReportSheet` with «Скопировать»; `SupportContact.address`, the one
  recipient, empty until the lead sets it. `Licences.swift` (v1.12, More's small print until then): About's last part,
  each work the app or the scan server uses with its licence linked to the full text (`Licences.entries`; the pieces
  the app carries, `starterEntry`, v1.17).

## The contract others may rely on

- `Account` is the one owner of the sign-in, the plan, the profile and the environment; the panels read it and call
  its methods, and keep only what they show (`editing`, the profile's draft).
- The words the sheet alone names are Workspace's pair; the panels' are this folder's (`tests/shared/i18n.test.mjs`).

## The state it owns

The sign-in and its name (MSAL, `defaults`), a tester's plan (`ml-test-plan`), the API's last answers (`ml-last-…`), the environment, saving online
(`account.saveOnline`), the sync records, bases and the playlists' record in Application Support (written only by `CloudSync` and its `PlaylistsSync`; the library's
Delete marks one through `CloudSync.markDeletedHere`, which a pass under way keeps, E-sync-1). The profile's draft lives only while the editor is open.

## Baseline entries that protect it

UX baseline: `SET-01` (Settings), `SCAN-02` (the engine's choice, in «О приложении» · «Для проверки» since v1.13), `SIGN-01` («Войдите снова» with «Войти»,
`Baseline/SignInBaselineTests`). Quality ratchet: the folder edges of
`Account.swift`, `CloudSync.swift`, `OnlineProjects.swift`, `TestLibrary.swift` (none of the Settings files since v1.6
i-14).
