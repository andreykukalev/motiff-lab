import SwiftUI

/// The Check drawer (0018 section 9, the web app's `.check-sheet`): where the doubts come from, the bars still to check with
/// their reasons, Show, Fix notes and Looks right, a recording's note lengths to check, then the bars checked, to check
/// again. Over the right of the page in landscape and the lower half in portrait, as Insights.
struct CheckDrawer<MarksReading: View>: View {
    /// The score, for the parts of Check about a scan's pages, which select on it.
    let score: ScoreController
    @ObservedObject var checkModel: CheckModel
    @ObservedObject var selectionModel: SelectionModel
    let text: UIText
    let close: () -> Void
    /// «Что не так?» on notes read from a PDF (v1.6 c-14b3): false on notes only shown, which take no marks (E-scan-16).
    let marking: Bool
    /// «Распознать заново с отметками» under the marks (built by Workspace, `MarkedReadingCheck`).
    let marksReading: MarksReading
    /// "‹ More" when opened from More: closes the drawer and opens More again (testing item 20); nil from elsewhere.
    var back: (label: String, action: () -> Void)?
    /// The piece of the layer the list keeps to, after Open (version 0.5, Check by piece), by its first bar; nil for every piece.
    @State private var shownPiece: Int?

    var body: some View {
        let check = checkModel.check
        let how = check.how(text)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: CGFloat.ds("s-2")) {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    if let back {
                        BackChip(label: back.label, text: text, action: back.action)
                            .padding(.leading, -CGFloat.ds("s-2"))
                    }
                    Text(text["check.title"]).overline()
                    Text(check.heading(text))
                        .dsType(.heading)
                        .foregroundStyle(Color.ds("ink"))
                        .accessibilityAddTraits(.isHeader)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: close) {
                    Icon(name: "close").frame(width: 32, height: 32)
                }
                .buttonStyle(BarActionStyle())
                .accessibilityLabel(text["check.close"])
            }
            .padding(.leading, CGFloat.ds("s-6"))
            .padding(.trailing, CGFloat.ds("s-4"))
            .padding(.top, CGFloat.ds("s-4"))
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                    if !how.isEmpty {
                        Text(how)
                            .dsType(.caption)
                            .foregroundStyle(Color.ds("ink-2"))
                    }
                    if check.open == 0 && check.hasFlags {
                        Text(text["check.allDoneHint"])
                            .dsType(.caption)
                            .foregroundStyle(Color.ds("ink-2"))
                    }
                    if !checkModel.editsOn {
                        // «Мои правки» off (version 0.5): the notes are as recognised and Fix notes waits for them on.
                        Text(text["edits.off"])
                            .dsType(.caption)
                            .foregroundStyle(Color.ds("ink-2"))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // A scan's pages in doubt, from the page reports kept with it (v0.4, «Фото страниц»).
                    PhotoPagesCheck(pages: check.pages, text: text) { score.selectBars($0.lowerBound, $0.upperBound, extend: false) }
                    // The PDF's pages no engine read, at their place, with «Повторить» (v1.5 i-7; built by Workspace).
                    score.unreadPagesCheck(text)
                    ReadingMarksSection(checkModel: checkModel, marking: marking, text: text, reading: marksReading)
                    if !check.pieces.isEmpty {
                        // Check by piece (version 0.5): the pieces of the layer with their bars to check.
                        Text(text["checkPieces.title"]).overline().padding(.top, CGFloat.ds("s-2"))
                        ForEach(check.pieces) { piece in pieceEntry(piece) }
                    }
                    ForEach(check.openBars(in: check.pieces.first { $0.firstBar == shownPiece })) { bar in openEntry(bar) }
                    if !check.lengths.isEmpty {
                        // A recording's note lengths are heard less surely than their starts (#352): shown apart, under
                        // their own heading unless no bar is open, when the title says it (E-sheets-1).
                        if check.open > 0 {
                            Text(text["check.lengthsHeading"]).overline().padding(.top, CGFloat.ds("s-2"))
                        }
                        Text(text["check.lengthsHint"])
                            .dsType(.caption)
                            .foregroundStyle(Color.ds("ink-2"))
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(check.lengths) { bar in lengthsEntry(bar) }
                    }
                    if !check.resolvedBars.isEmpty {
                        Text(text["check.resolvedHeading"]).overline().padding(.top, CGFloat.ds("s-2"))
                        ForEach(check.resolvedBars) { bar in resolvedEntry(bar) }
                    }
                }
                .padding(.leading, CGFloat.ds("s-6"))
                .padding(.trailing, CGFloat.ds("s-5"))
                .padding(.vertical, CGFloat.ds("s-4"))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color.ds("surface"))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["check.title"])
    }

    /// A piece of the layer: its title and bars, its bars to check, Open (the list keeps to its bars; again, every piece's)
    /// and Looks right for the whole piece, one change music-core makes (`check.resolve` with its bars).
    private func pieceEntry(_ piece: CheckShelf.PieceEntry) -> some View {
        let shown = shownPiece == piece.firstBar
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(piece.title)
                    .font(DesignTokens.font(weight: 600, size: 15))
                    .foregroundStyle(Color.ds("ink"))
                Text(text.format("bars.range", String(piece.firstBar), String(piece.lastBar)))
                    .dsType(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.ds("ink-2"))
            }
            Text(piece.open > 0 ? text.count("check.toReview", piece.open) : text["checkPieces.done"])
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
            HStack(spacing: CGFloat.ds("s-2")) {
                if piece.open > 0 || shown {
                    Button(text[shown ? "checkPieces.all" : "checkPieces.open"]) { shownPiece = shown ? nil : piece.firstBar }
                        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                        .accessibilityAddTraits(shown ? .isSelected : [])
                }
                if piece.open > 0 {
                    Button(text["scanCheck.looksRight"]) { checkModel.resolveCheckPiece(first: piece.firstBar, last: piece.lastBar) }
                        .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                }
            }
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shown ? Color.ds("accent-tint") : Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(shown ? Color.ds("accent") : Color.ds("hairline")))
        .accessibilityElement(children: .contain)
    }

    private func openEntry(_ bar: CheckShelf.BarFlags) -> some View {
        let selected = selectionModel.selection?.firstBar == bar.bar
        let fixing = checkModel.corrections?.bar == bar.bar
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                CheckFlagSign()
                Text(text.format("check.bar", String(bar.bar)))
                    .font(DesignTokens.font(weight: 600, size: 15))
                    .foregroundStyle(Color.ds("ink"))
                Tag(text: CheckShelf.reasonNames(bar.flags, text), kind: .warn)
            }
            ForEach(CheckShelf.explanations(bar.flags), id: \.self) { explanation in
                Text(explanation)
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            // The bar tapped where the scan's engines disagree (v1.3 i-2) or one read it again (v1.6 c-14b3): its crop and readings.
            if selected, let review = checkModel.scanReview, bar.reviewed {
                ScanReviewBlock(
                    entry: review.bar(bar.bar), crop: checkModel.scanCrops[bar.bar], bar: bar.bar, chosen: checkModel.variantChoice.engines(in: bar.bar),
                    editsOn: checkModel.editsOn, busy: checkModel.puttingVariant, text: text, choose: { checkModel.chooseVariant($0, bar: bar.bar) }, undo: { checkModel.undoVariant() }
                )
            }
            FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                Button(text["scanCheck.show"]) { checkModel.showCheckBar(bar.bar) }
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .disabled(bar.span == nil)
                Button(text["check.fix"]) { checkModel.fixCheckBar(bar.bar) }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .disabled(bar.span == nil || !checkModel.editsOn)
                // What the page prints there, for the next reading of notes read from a PDF (v1.6 c-14b3).
                if marking && checkModel.check.takesMarks {
                    WhatsWrongMenu(checkModel: checkModel, bars: bar.bar...bar.bar, text: text)
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
                Button(text["scanCheck.looksRight"]) { checkModel.resolveCheck(bar.bar, true) }
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
            }
            if fixing, let corrections = checkModel.corrections {
                CorrectionsList(checkModel: checkModel, corrections: corrections, text: text)
            }
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? Color.ds("accent-tint") : Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(selected ? Color.ds("accent") : Color.ds("hairline")))
        .accessibilityElement(children: .contain)
    }

    private func lengthsEntry(_ bar: UncertainLengthsEntry) -> some View {
        let locale = Locale(identifier: text.language)
        let names = bar.names.enumerated().map { $0.offset == 0 ? $0.element : $0.element.lowercased(with: locale) }.joined(separator: ", ")
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(text.format("check.bar", String(bar.bar)))
                    .font(DesignTokens.font(weight: 600, size: 15))
                    .foregroundStyle(Color.ds("ink"))
                Text(text.count("check.lengthsNotes", bar.noteIds.count) + " · " + names)
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
            }
            ForEach(bar.texts, id: \.self) { explanation in
                Text(explanation)
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(text["scanCheck.show"]) { checkModel.showCheckBar(bar.bar) }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                .disabled(bar.span == nil)
        }
        .padding(.vertical, CGFloat.ds("s-1"))
        .accessibilityElement(children: .contain)
    }

    private func resolvedEntry(_ bar: CheckShelf.BarFlags) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Icon(name: "check", size: CGFloat.ds("icon-s")).foregroundStyle(Color.ds("ink-2"))
                Text(text.format("check.bar", String(bar.bar)))
                    .font(DesignTokens.font(weight: 600, size: 15))
                    .foregroundStyle(Color.ds("ink"))
                Text(CheckShelf.reasonNames(bar.flags, text))
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
            }
            HStack(spacing: CGFloat.ds("s-2")) {
                Button(text["scanCheck.show"]) { checkModel.showCheckBar(bar.bar) }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .disabled(bar.span == nil)
                Button(text["scanCheck.again"]) { checkModel.resolveCheck(bar.bar, false) }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .accessibilityHint(text["scanCheck.againHint"])
            }
        }
        .padding(.vertical, CGFloat.ds("s-1"))
    }
}

/// Fix notes on a bar (S1-I7; the web app's note corrections under Fix notes): each note a step higher or lower, earlier or
/// later, shorter or longer, softer or louder, taken out or put back as imported; the last correction undone; the notes
/// taken out, to put back. Each correction is kept with the piece, and the score is engraved again.
struct CorrectionsList: View {
    let checkModel: CheckModel
    let corrections: NoteCorrections
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["correct.hint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CGFloat.ds("s-2")) {
                Button(text["correct.undo"]) { checkModel.undoCorrection() }
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .disabled(corrections.count == 0)
                    .accessibilityHint(text["correct.undoHint"])
                Text(text.count("correct.inLog", corrections.count)).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
            ForEach(corrections.notes) { note in row(note) }
            if !corrections.removed.isEmpty {
                Text(text.format("correct.removed", corrections.removed.map { text.format("correct.noteAt", $0.name, $0.place.text(text)) }.joined(separator: ", ")))
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(corrections.removed) { removed in
                    Button(text.format("correct.revertAt", removed.name, removed.place.text(text))) { checkModel.revertNote(removed.id) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
        }
        .padding(.top, CGFloat.ds("s-1"))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["correct.label"])
    }

    private func row(_ note: NoteCorrections.Entry) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(note.name)
                    .font(DesignTokens.font(weight: 600, size: 15))
                    .foregroundStyle(Color.ds("ink"))
                Text(note.place.text(text)).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                if note.edited { Tag(text: text["notes.editedByYou"], kind: .warn) }
            }
            if note.taken {
                Text(text["performance.takenNote"]).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: CGFloat.ds("s-3")) {
                    stepper(text["notes.note"], note.name, down: (text["notes.lower"], true), up: (text["notes.higher"], true)) { checkModel.correctNote(note.id, pitch: $0) }
                    stepper(text["notes.where"], "", down: (text["notes.earlier"], note.canEarlier), up: (text["notes.later"], true)) { checkModel.correctNote(note.id, onset: $0) }
                }
                HStack(spacing: CGFloat.ds("s-3")) {
                    stepper(text["notes.length"], note.length, down: (text["notes.shorter"], note.canShorter), up: (text["notes.longer"], true)) { checkModel.correctNote(note.id, length: $0) }
                    stepper(text["notes.velocity"], String(note.velocity), down: (text["notes.softer"], note.velocity > 1), up: (text["notes.louder"], note.velocity < 127)) { checkModel.correctNote(note.id, velocity: $0) }
                }
                HStack(spacing: CGFloat.ds("s-2")) {
                    Button(text["notes.remove"]) { checkModel.removeNote(note.id) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                        .accessibilityHint(text["notes.removeFromPieceHint"])
                    if note.edited {
                        Button(text["notes.revert"]) { checkModel.revertNote(note.id) }
                            .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                            .accessibilityHint(text["notes.revertHint"])
                    }
                }
            }
        }
        .padding(CGFloat.ds("s-2"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-s")).strokeBorder(note.edited ? Color.ds("warning") : Color.ds("hairline")))
        .accessibilityElement(children: .contain)
    }

    /// A value with a step down and a step up, each said as what it does. Not repeated while held, unlike the app's other
    /// number steppers (v1.5): each step is a correction that engraves the score again.
    private func stepper(_ label: String, _ value: String, down: (String, Bool), up: (String, Bool), step: @escaping (Int) -> Void) -> some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            Button { step(-1) } label: { Text("−").frame(minWidth: CGFloat.ds("icon-s")) }
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                .disabled(!down.1)
                .accessibilityLabel(down.0)
            VStack(alignment: .leading, spacing: 0) {
                Text(label).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                if !value.isEmpty { Text(value).dsType(.label).foregroundStyle(Color.ds("ink")) }
            }
            Button { step(1) } label: { Text("+").frame(minWidth: CGFloat.ds("icon-s")) }
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                .disabled(!up.1)
                .accessibilityLabel(up.0)
        }
    }
}
