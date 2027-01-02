import UIKit
import XCTest

/// «Настройки» (canvas B-97, B-98, B-156, B-160, B-161): the account signed in to a pretended API (PretendedServer) with its
/// plan, the saving online, the name and the deleting asked and not done; «ИИ» before the assistant's consent, with it
/// given and withdrawn; and the account with nobody signed in, with «Оформление», «Чтение нот» and «О приложении» (B-133, B-96, B-138).
@MainActor
final class PolkaSettingsUITests: XCTestCase {
    func testTheAccountAndTheAssistantsConsent() throws { try signedIn(.light) }
    func testTheAccountAndTheAssistantsConsentDark() throws { try signedIn(.dark) }

    func testTheAccountWithNobodySignedIn() throws { try signedOut(.light) }
    func testTheAccountWithNobodySignedInDark() throws { try signedOut(.dark) }

    private func signedIn(_ look: ScreensLook) throws {
        try settings("settings", look, PretendedServer().arguments()) { piece in
            let walk = piece.walk
            try walk.need(walk.said("Тариф: Pro"), "the plan", timeout: 15)
            // How many are saved is the switch's hint, which XCTest cannot read: «Сохранить» waits while the saving goes on.
            try walk.see("the pieces saved online", timeout: 15) { walk.button("Сохранить").isEnabled }
            walk.shot("settings-1-account", settle: 2)
            try walk.press(walk.button("Имя и фото"), "«Имя и фото»")
            try walk.need(walk.button("Сохранить имя и фото"), "the profile's dialog")
            walk.shot("settings-2-profile")
            try walk.press(walk.button("Отмена"), "«Отмена»")
            try walk.press(walk.button("Удалить учётную запись…"), "«Удалить учётную запись…»")
            try walk.need(walk.said("Сотрутся навсегда"), "what goes and what stays", timeout: 15)
            walk.shot("settings-3-delete")
            try walk.press(walk.button("Отмена"), "«Отмена»")

            // By its id: the library under «Настройки» has a «Разделы» of its own.
            if !look.wide { try walk.press(walk.element(id: "ml-settings-sections-open"), "«Разделы» of «Настройки»") }
            try walk.press(walk.button("ИИ"), "«ИИ»")
            let consent = walk.element(id: "ml-settings-consent")
            try walk.need(walk.said("Согласие не дано"), "no consent yet", timeout: 10)
            walk.shot("settings-4-ai")
            try walk.press(consent, "«Дать согласие»")
            try walk.need(walk.said("Согласие дано"), "the consent given")
            walk.shot("settings-5-ai-given")
            try walk.press(consent, "«Отозвать согласие»")
            try walk.need(walk.said("Согласие отозвано"), "the consent withdrawn")
        }
    }

    private func signedOut(_ look: ScreensLook) throws {
        try settings("settings-signed-out", look, []) { piece in
            try piece.walk.need(piece.walk.said("Вы не вошли"), "nobody signed in")
            piece.walk.shot("settings-signed-out")
            try look(at: "Оформление", "ml-settings-appearance", piece)
            try look(at: "Чтение нот", "ml-settings-reading", piece)
            try look(at: "О приложении", "ml-settings-about", piece)
            try piece.walk.press(piece.walk.element(id: "ml-settings-about-piano"), "«Звук фортепиано»")
            try piece.walk.need(piece.walk.said("Salamander"), "whose the piano's sound is")
            piece.walk.shot("settings-about-open")
        }
    }

    /// A page of «Настройки» opened by its section and photographed.
    private func look(at section: String, _ page: String, _ piece: WorkedPiece) throws {
        let walk = piece.walk
        if !piece.look.wide { try walk.press(walk.element(id: "ml-settings-sections-open"), "«Разделы» of «Настройки»") }
        try walk.press(walk.button(section), "«\(section)»")
        try walk.need(walk.element(id: page), "the page «\(section)»", timeout: 10)
        walk.shot(String(page.dropFirst("ml-".count)))
    }

    /// «Настройки» opened from the library, on «Учётная запись и тариф».
    private func settings(_ name: String, _ look: ScreensLook, _ arguments: [String], _ body: (WorkedPiece) throws -> Void) throws {
        try WorkedPiece.launched(name, look, of: self, ["-ml-screens-worked"] + arguments) { walk in
            try walk.need(walk.button(look.wide ? "Настройки" : "Разделы"), "the library", timeout: 30)
            let piece = WorkedPiece(walk: walk, look: look)
            try piece.section("Настройки")
            try body(piece)
        }
    }
}
