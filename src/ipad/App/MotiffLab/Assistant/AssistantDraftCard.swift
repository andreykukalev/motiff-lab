import SwiftUI

extension AssistantDraftOffer {
    /// One edit in words: "Remove 3.R.2 (E5)", "3.R.1: E5 · 1/4 · 1/8 → F5 · 1/4 · 1/8", "Add G4 in bar 3".
    static func words(_ edit: Edit, _ text: UIText) -> String {
        let note = [edit.address, (edit.before ?? edit.after)?.pitch].compactMap { $0 }.joined(separator: " · ")
        switch edit.kind {
        case "remove":
            return text.format("padAssistant.editRemove", note)
        case "add":
            return text.format("padAssistant.editAdd", edit.after?.pitch ?? "", String(edit.after?.bar ?? 0))
        default:
            return text.format("padAssistant.editChange", edit.address ?? "", describe(edit.before), describe(edit.after))
        }
    }

    private static func describe(_ values: Values?) -> String {
        guard let values else { return "" }
        return [values.pitch, values.at, values.length].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// A draft of the assistant as the iPad shows it (#582 item 17.3): framed in plum, what the app composed, with the bars it
/// covers, what changes in the engine's words, the notes it changes, and Accept and Cancel; once decided, what became of
/// it, with Undo once accepted (one Undo takes the whole draft back, as on the web). The draft is not engraved over the
/// bars or heard before Accept here: the facade has no call for that yet.
struct AssistantDraftCard: View {
    let draft: AssistantDraftOffer
    let text: UIText
    var busy = false
    let accept: () -> Void
    let cancel: () -> Void
    /// Undo on it once accepted: the whole draft goes at once.
    let undo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text.format("assistantDraft.overline", bars)).overline()
            if let title = draft.title {
                Text(title).dsType(.bodyStrong).foregroundStyle(Color.ds("ink"))
            }
            if !draft.explanation.isEmpty {
                Text(draft.explanation).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(draft.edits.enumerated()), id: \.offset) { _, edit in
                Text(AssistantDraftOffer.words(edit, text)).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
            ForEach(draft.flags, id: \.self) { flag in
                Text(flag).dsType(.caption).foregroundStyle(Color.ds("warning"))
            }
            Text(text["assistantDraft.byEngine"]).dsType(.caption).foregroundStyle(Color.ds("ink-3"))
            if let problem = draft.problem {
                Text(problem.isEmpty ? text["assistantDraft.stale"] : problem).dsType(.caption).foregroundStyle(Color.ds("danger"))
            }
            decision
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("plum-tint"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("plum")))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text.format("assistantDraft.cardLabel", bars))
    }

    @ViewBuilder private var decision: some View {
        switch draft.state {
        case .proposed:
            HStack(spacing: CGFloat.ds("s-2")) {
                Spacer(minLength: 0)
                Button(text["assistantDraft.cancel"], action: cancel)
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                Button(text["repair.accept"], action: accept)
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                    .disabled(busy)
            }
        case .accepted:
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(text["padAssistant.accepted"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                Spacer(minLength: 0)
                Button(text["repair.undo"], action: undo)
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .disabled(busy)
            }
        case .cancelled:
            Text(text["padAssistant.cancelled"]).dsType(.caption).foregroundStyle(Color.ds("ink-3"))
        }
    }

    private var bars: String {
        guard let first = draft.firstBar, let last = draft.lastBar else { return "" }
        return barsText(first, last, text)
    }
}
