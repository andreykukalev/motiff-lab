import Combine
import SwiftUI
import UIKit

/// The keyboard and the page-turner pedal on a recording's screen (kit rules, «Запись: экран»): the pedal's way forward plays the segment
/// from its start, or with the plate «Один звук» open both its ways go by the sounds; Space plays and stops; what a
/// finger does on the wave has keys too (PolkaRecordingKeyAction). The keys go to the first responder, so this view with nothing to see is it while the screen
/// `takes` them; a field typed in takes them over, and with the field gone they are this view's again.
struct PolkaRecordingKeys: UIViewRepresentable {
    let session: PolkaRecordingSession
    let takes: Bool

    func makeUIView(context: Context) -> Keys {
        let view = Keys()
        view.pageKeys.turns = { true }
        view.pageKeys.turned = { [weak session] in session?.turn(later: $0 > 0) }
        view.play = { [weak session] in session?.play() }
        view.text = session.text
        view.act = { [weak session] key in if let session { key.act(session) } }
        return view
    }

    func updateUIView(_ view: Keys, context: Context) {
        view.takes = takes
    }

    final class Keys: UIView {
        let pageKeys = PageTurnKey(typing: { Typing.shared.focus.editing })
        var play: () -> Void = {}
        var text: UIText?
        var act: (PolkaRecordingKeyAction) -> Void = { _ in }
        var takes = false {
            didSet { if takes != oldValue { claim() } }
        }
        /// A field anywhere let the keyboard go, one over the screen included («Сведения о пьесе»).
        private var untyped: AnyCancellable?

        override var canBecomeFirstResponder: Bool { takes }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            untyped = window == nil ? nil : Typing.shared.$focus.map(\.editing).removeDuplicates().filter { !$0 }
                .sink { [weak self] _ in self?.claim() }
        }

        private func claim() {
            guard window != nil else { return }
            // After the update of the views in which a field may be on its way out.
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if !takes {
                    if isFirstResponder { resignFirstResponder() }
                } else if !Typing.shared.focus.editing {
                    // Not from the next field, typed in as the one before it ended: its own end asks again.
                    becomeFirstResponder()
                }
            }
        }

        override var keyCommands: [UIKeyCommand]? {
            pageKeys.commands(super.keyCommands, action: #selector(turnKey(_:))) + pageKeys.playCommand(#selector(playKey))
                + (text.map { PolkaRecordingKeyAction.commands($0, action: #selector(actKey(_:))) } ?? [])
        }

        @objc private func turnKey(_ command: UIKeyCommand) { pageKeys.press(command) }

        @objc private func playKey() { play() }

        @objc private func actKey(_ command: UIKeyCommand) {
            if let key = PolkaRecordingKeyAction.of(command) { act(key) }
        }
    }
}
