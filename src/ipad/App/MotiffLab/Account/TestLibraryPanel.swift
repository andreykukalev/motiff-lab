import SwiftUI

/// The clear in Settings · About: the button, its confirmation and what it came to.
struct TestLibraryPanel: View {
    @ObservedObject var account: Account
    let text: UIText
    @State private var asking = false
    @State private var clearing = false
    @State private var outcome: TestLibrary.Outcome?

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Button(text["testLibrary.clear"]) { asking = true }
                .buttonStyle(DSButtonStyle(kind: .danger, compact: true))
                .disabled(clearing)
            Text(text["testLibrary.hint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            if clearing { ProgressView() }
            if let outcome {
                Text(message(outcome)).dsType(.caption).foregroundStyle(Color.ds(isProblem(outcome) ? "danger" : "ink-2"))
            }
        }
        .alert(text["testLibrary.confirmTitle"], isPresented: $asking) {
            Button(text["testLibrary.confirm"], role: .destructive) {
                clearing = true
                outcome = nil
                Task {
                    outcome = await TestLibrary.clear(account)
                    clearing = false
                }
            }
            Button(text["common.cancel"], role: .cancel) {}
        } message: {
            Text(text["testLibrary.confirmMessage"])
        }
    }

    private func message(_ outcome: TestLibrary.Outcome) -> String {
        switch outcome {
        case .cleared(let pieces, 0): text.count("testLibrary.cleared", pieces)
        case .cleared(_, let failed): text.count("testLibrary.clearedFailed", failed)
        case .refused(let refusal): text[refusal.key]
        }
    }

    private func isProblem(_ outcome: TestLibrary.Outcome) -> Bool {
        if case .cleared(_, 0) = outcome { return false }
        return true
    }
}
