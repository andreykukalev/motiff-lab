import UIKit
import XCTest

/// The account's button at the foot of «Ещё» and the small windows it opens over the piece (canvas AC-01, AC-02, AC-04…AC-06,
/// AC-18): with nobody signed in, the sign-in and the new account; signed in to a pretended API (PretendedServer), whose account it
/// is, and the way to «Учётная запись и тариф». The piece stays where it was.
@MainActor
final class PolkaAccountUITests: XCTestCase {
    func testSigningInFromThePiece() throws { try signedOut(.light) }
    func testSigningInFromThePieceDark() throws { try signedOut(.dark) }

    func testTheAccountFromThePiece() throws { try signedIn(.light) }
    func testTheAccountFromThePieceDark() throws { try signedIn(.dark) }

    func testSigningInFromThePiecePortrait() throws { try signedOut(.lightPortrait) }
    func testSigningInFromThePieceHalf() throws { try signedOut(.half) }
    func testTheAccountFromThePiecePortrait() throws { try signedIn(.lightPortrait) }

    private func signedOut(_ look: ScreensLook) throws {
        try WorkedPiece.journey("account-signed-out", look, of: self) { piece in
            let walk = piece.walk
            let before = try walk.until("the notes") { $0.screen == "score" && $0.ready }
            let button = try accountButton(walk)
            XCTAssertEqual(button.label, "Войти в учётную запись")
            walk.shot("account-1-more-signed-out")
            try walk.press(button, "the account's button")
            try walk.need(walk.said("Впервые здесь?"), "the sign-in's window")
            walk.shot("account-2-sign-in")
            try walk.press(walk.button("Создать учётную запись"), "«Создать учётную запись»")
            try walk.need(walk.said("Придумайте пароль"), "the new account's window")
            walk.shot("account-3-new-account")

            // Nothing typed: the line under the mail's field, and nothing asked of the service.
            try walk.press(walk.element(id: "ml-signin-go"), "the main button")
            try walk.need(walk.said("Введите почту."), "what is wrong, at the field")
            walk.shot("account-4-no-mail")
            try walk.press(walk.button("Закрыть"), "the window's close")
            try walk.until("the notes where they were") { $0.screen == "score" && $0["scroll"] == before["scroll"] && $0["across"] == before["across"] }
        }
    }

    private func signedIn(_ look: ScreensLook) throws {
        try WorkedPiece.journey("account-signed-in", look, of: self, try PretendedServer().arguments()) { piece in
            let walk = piece.walk
            let button = try accountButton(walk)
            XCTAssertTrue(button.label.hasSuffix("вход выполнен"), button.label)
            walk.shot("account-5-more-signed-in")
            try walk.press(button, "the account's button")
            try walk.need(walk.button("Выйти"), "the account's window")
            try walk.need(walk.button(beginning: "Тариф"), "the plan")
            walk.shot("account-6-account", settle: 2)
            try walk.press(walk.button(beginning: "Тариф"), "the plan's row")
            try walk.need(walk.button("Удалить учётную запись…"), "«Учётная запись и тариф»", timeout: 15)
        }
    }

    private func accountButton(_ walk: Walk) throws -> XCUIElement {
        try walk.press(walk.button("Ещё: о пьесе, источники нот, настройки"), "«Ещё»")
        return try walk.need(walk.element(id: "ml-more-account"), "the account's button")
    }
}
