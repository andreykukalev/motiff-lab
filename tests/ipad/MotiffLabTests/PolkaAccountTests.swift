import XCTest
@testable import MotiffLab

/// «Учётная запись и тариф» of «Настройки» (canvas B-97, B-156, B-161; kit rules, «Ответы разработчику об ассистенте,
/// 23.12»): its words, and the account deleted only after what would be lost was named.
@MainActor
final class PolkaAccountTests: XCTestCase {
    private let russian = PolkaAccountWords(text: UIText(language: "ru"))
    private let english = PolkaAccountWords(text: UIText(language: "en"))

    func testTheListHoldsOnlyThePartsThatAreDone() {
        XCTAssertEqual(PolkaSettingsSection.allCases.map { $0.title(UIText(language: "ru")) },
            ["Учётная запись и тариф", "Оформление", "Рука", "Названия нот", "Чтение нот", "ИИ", "О приложении"])
    }

    func testThePlayerIsNamedOverTheirEmail() {
        let named = russian.identity(name: "Ирина Смирнова", email: "irina.s@example.com")
        XCTAssertEqual(named.title, "Ирина Смирнова")
        XCTAssertEqual(named.line, "irina.s@example.com · вход выполнен")
        let unnamed = russian.identity(name: "irina.s@example.com", email: "irina.s@example.com")
        XCTAssertEqual(unnamed.title, "irina.s@example.com")
        XCTAssertEqual(unnamed.line, "вход выполнен", "the email is not said twice")
        XCTAssertEqual(russian.identity(name: "", email: nil).title, "Учётная запись")
        XCTAssertEqual(PolkaProfilePhoto.initials("Ирина Смирнова"), "ИС")
        XCTAssertEqual(PolkaProfilePhoto.initials("irina.s@example.com"), "I")
        XCTAssertEqual(PolkaProfilePhoto.initials(nil), "")
        XCTAssertEqual(PolkaProfilePhoto.initials("  "), "")
    }

    func testThePlanIsNeverGuessed() {
        let free = AccountPlan(plan: .free, isTester: false, chosen: nil, features: [])
        let pro = AccountPlan(plan: .pro, isTester: false, chosen: nil, features: [])
        XCTAssertEqual(russian.plan(free, failed: false, expired: false), "Тариф: бесплатный")
        XCTAssertEqual(russian.plan(pro, failed: false, expired: false), "Тариф: Pro")
        XCTAssertEqual(russian.plan(nil, failed: false, expired: false), "Тариф: спрашиваю сервер…")
        XCTAssertEqual(russian.plan(nil, failed: true, expired: false), "Тариф неизвестен: сервер не ответил")
        XCTAssertEqual(russian.plan(nil, failed: false, expired: true), "Тариф неизвестен: войдите снова", "never as a server that did not answer")
    }

    func testTheSavingSaysHowItIs() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        func said(_ words: PolkaAccountWords, on: Bool = true, syncing: Bool = false, _ kept: LibrarySync.Kept, over: Int = 0, pro: Bool = false) -> String {
            words.saving(on: on, syncing: syncing, kept: kept, overQuota: over, isPro: pro, now: now)
        }
        let kept = LibrarySync.Kept.pieces(214, listed: now)
        XCTAssertEqual(said(russian, kept), "Сохранено 214 из 300 бесплатных · последнее только что")
        XCTAssertEqual(said(russian, kept, pro: true), "Сохранено 214 · последнее только что")
        XCTAssertEqual(said(russian, .pieces(214, listed: now.addingTimeInterval(-600))),
                       "Сохранено 214 из 300 бесплатных · последнее 10 минут назад")
        XCTAssertEqual(said(russian, on: false, kept), "Выключено: изменения остаются только на этом iPad")
        XCTAssertEqual(said(russian, syncing: true, kept), "Сохраняю…")
        XCTAssertEqual(said(russian, .unreachable), "Не получилось: нет сети или сервер не ответил")
        XCTAssertEqual(said(russian, .signInExpired), "Не сохраняется: войдите снова")
        XCTAssertTrue(said(russian, .pieces(300, listed: now), over: 2).hasSuffix("2 пьесы только на этом iPad: бесплатное место онлайн заполнено"))
        XCTAssertEqual(said(english, kept), "214 of 300 free ones saved · last just now")
    }

    /// A line that would name nothing is not there (kit: «строки с нулём не показываются»).
    func testWhatGoesNamesOnlyWhatThereIs() {
        let always = "имя, фото, онлайн-копии плейлистов и стопки пьес"
        XCTAssertEqual(russian.erased(others: 211, missing: 3, edited: 0), ["онлайн-копии остальных 211 пьес", always])
        XCTAssertEqual(russian.erased(others: 5, missing: 0, edited: 0), ["онлайн-копии 5 пьес", always])
        XCTAssertEqual(russian.erased(others: 0, missing: 3, edited: 0), [always])
        XCTAssertEqual(russian.erased(others: 5, missing: 0, edited: 2),
                       ["онлайн-версии 2 пьес: в них могут быть правки, которых нет на этом iPad", "онлайн-копии 5 пьес", always], "what is nowhere else comes first")
        XCTAssertEqual(russian.text.count("polkaSettings.delete.missing", 3), "3 пьесы пропадут целиком: их нет на этом iPad")
        XCTAssertEqual(russian.text.count("polkaSettings.delete.missing", 1), "1 пьеса пропадёт целиком: её нет на этом iPad")
    }

    /// What the server and the sync would do, counted.
    private final class Online {
        var kept: Int?
        var missing: Int
        var edited = 0
        /// The pieces that come of those asked for.
        var comes: Int
        var outcome: Account.OnlineDeletion
        private(set) var deletions = 0

        init(kept: Int?, missing: Int, comes: Int = 0, outcome: Account.OnlineDeletion = .done) {
            self.kept = kept
            self.missing = missing
            self.comes = comes
            self.outcome = outcome
        }

        @MainActor var deletion: PolkaAccountDeletion {
            PolkaAccountDeletion(.init(read: { self.kept.map { (kept: $0, missing: self.missing, edited: self.edited) } },
                                       getMissing: { self.missing -= self.comes },
                                       delete: {
                                           self.deletions += 1
                                           return self.outcome
                                       }))
        }
    }

    func testNothingIsDeletedUntilWhatIsOnlineIsKnown() async {
        let online = Online(kept: nil, missing: 0)
        let deletion = online.deletion
        var deleted = await deletion.delete()
        XCTAssertFalse(deleted, "not read yet")
        await deletion.read()
        XCTAssertEqual(deletion.step, .unread)
        deleted = await deletion.delete()
        XCTAssertFalse(deleted, "could not be read")
        XCTAssertEqual(online.deletions, 0)

        online.kept = 214
        online.missing = 3
        await deletion.read()
        XCTAssertEqual(deletion.step, .asking)
        XCTAssertEqual(deletion.missing, 3)
        XCTAssertEqual(deletion.others, 211)
        deleted = await deletion.delete()
        XCTAssertTrue(deleted)
        XCTAssertEqual(online.deletions, 1)
    }

    func testThePiecesNotHereAreGotFirstAndThoseThatDidNotComeStayNamed() async {
        let online = Online(kept: 214, missing: 3, comes: 2)
        let deletion = online.deletion
        await deletion.read()
        await deletion.getMissing()
        XCTAssertEqual(deletion.missing, 1)
        XCTAssertEqual(deletion.others, 213, "the two that came are here now")
        XCTAssertEqual(deletion.problem, .notAllCame)

        online.comes = 1
        await deletion.getMissing()
        XCTAssertEqual(deletion.missing, 0)
        XCTAssertNil(deletion.problem)
        XCTAssertEqual(online.deletions, 0, "getting deletes nothing")
    }

    func testADeletingTheServerRefusedIsSaidAndMayBeTriedAgain() async {
        let online = Online(kept: 1, missing: 0, outcome: .failed)
        let deletion = online.deletion
        await deletion.read()
        var deleted = await deletion.delete()
        XCTAssertFalse(deleted)
        XCTAssertEqual(deletion.problem, .notDeleted)
        XCTAssertEqual(deletion.step, .asking)
        online.outcome = .readOnly
        deleted = await deletion.delete()
        XCTAssertFalse(deleted)
        XCTAssertEqual(deletion.problem, .readOnly)
        online.outcome = .done
        deleted = await deletion.delete()
        XCTAssertTrue(deleted)
        XCTAssertNil(deletion.problem)
    }
    /// E-account-3: a deleting that was not confirmed may have erased a part, so what is left online is read again.
    func testAfterADeletingNotConfirmedWhatIsOnlineIsReadAgain() async {
        let online = Online(kept: 214, missing: 3, outcome: .failed)
        online.edited = 2
        let deletion = online.deletion
        await deletion.read()
        XCTAssertEqual(deletion.edited, 2)
        online.kept = 100
        online.missing = 0
        online.edited = 0
        _ = await deletion.delete()
        XCTAssertEqual(deletion.others, 100)
        XCTAssertEqual(deletion.missing, 0)
        XCTAssertEqual(deletion.edited, 0)
        XCTAssertEqual(deletion.problem, .notDeleted)
        online.kept = nil
        _ = await deletion.delete()
        XCTAssertEqual(deletion.step, .unread)
        XCTAssertEqual(deletion.problem, .notDeleted, "still said")
    }

    /// E-account-11: the name saved here takes off no photo set on another device meanwhile, and a photo no name.
    func testOnlyWhatWasEditedIsSavedOverTheProfile() {
        let opened = PlayerProfile(name: "Анна", photo: nil)
        let now = PlayerProfile(name: "Анна", photo: "data:new")
        XCTAssertEqual(PlayerProfile(name: "Аня", photo: nil).over(now, since: opened), PlayerProfile(name: "Аня", photo: "data:new"))
        XCTAssertEqual(PlayerProfile(name: "Анна", photo: "data:mine").over(PlayerProfile(name: "Анна П.", photo: nil), since: opened),
                       PlayerProfile(name: "Анна П.", photo: "data:mine"))
        XCTAssertEqual(PlayerProfile(name: nil, photo: nil).over(now, since: now), PlayerProfile(name: nil, photo: nil), "both taken off")
    }
}
