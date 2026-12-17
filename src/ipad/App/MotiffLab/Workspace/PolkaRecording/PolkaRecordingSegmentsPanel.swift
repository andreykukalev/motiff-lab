import SwiftUI

/// «Отрезки записи» (canvas B-148; brief 4.13.10; Andrei's answer 1 of 16 December), opened by «Отрезки» on the
/// recording's shelf: the saved segments and the marks in one list, in the order of the recording. A touch of a
/// segment makes it the loop and plays it; of a mark, puts the sound at its point. Each row has a button that opens
/// «Переименовать» and «Удалить», which VoiceOver has as the row's actions too. Nothing kept yet, a piece opened to
/// read and a list that could not be read each say so. The list and its order are music-core's (`RecordingWorkKeeper`).
struct PolkaRecordingSegmentsPanel: View {
    @ObservedObject var session: PolkaRecordingSession

    private var text: UIText { session.text }

    var body: some View {
        let entries = session.entries
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if let nothing = session.keepsNothing { note(nothing).accessibilityIdentifier("ml-segments-read-only") }
            if entries.isEmpty {
                if session.settings.work != nil { note(text["polkaRecording.saved.empty"]).accessibilityIdentifier("ml-segments-empty") }
            } else {
                note(intro(marks: entries.contains(where: \.isMark)))
                VStack(spacing: PolkaSpace.xs) {
                    ForEach(entries) { entry in
                        PolkaRecordingEntryRow(session: session, entry: entry)
                    }
                }
            }
        }
    }

    /// B-148's sentence, and what a touch of a mark does while there is one.
    private func intro(marks: Bool) -> String {
        marks ? text["polkaRecording.saved.intro"] + " " + text["polkaRecording.saved.intro.marks"] : text["polkaRecording.saved.intro"]
    }

    private func note(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A row of «Отрезки записи» (B-148): the swatch of a place for a segment or a flag for a mark, the name in the
/// musician's hand (with none, «Отрезок» or «Метка» in the interface's own type), where it stands and how long a
/// segment is; the segment in the loop has the kit's selected look. At its end the button of what can be done with
/// it: a name given or changed, and its removal, which is told with the way back.
struct PolkaRecordingEntryRow: View {
    @ObservedObject var session: PolkaRecordingSession
    let entry: RecordingWorkAnswer.Segment
    @State private var menuOpen = false

    private var text: UIText { session.text }
    private var kind: String { entry.isMark ? "mark" : "segment" }
    private var renameTitle: String { text["polkaRecording.saved.\(entry.name == nil ? "name" : "rename").\(kind)"] }
    private var removeTitle: String { text["polkaRecording.saved.remove.\(kind)"] }

    var body: some View {
        let chosen = session.current?.id == entry.id
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        HStack(spacing: PolkaSpace.xs) {
            Button { session.open(entry) } label: { face }
                .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
                .polkaUnavailable(session.soundWaits)
                .accessibilityLabel(session.touchWords(of: entry))
                .polkaSelected(chosen)
                .accessibilityActions {
                    if session.keepsNothing == nil {
                        Button(renameTitle, action: rename)
                        Button(removeTitle, action: remove)
                    }
                }
            if session.keepsNothing == nil { more }
        }
        .padding(.leading, PolkaSpace.md)
        .padding(.trailing, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.panelHeader)
        .background(chosen ? PolkaColor.paper : Color.clear, in: shape)
        .overlay { shape.strokeBorder(chosen ? PolkaColor.ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
        .accessibilityIdentifier("ml-segments-row")
    }

    private var face: some View {
        HStack(spacing: PolkaSpace.sm) {
            if entry.isMark {
                PolkaIcon(.flag, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.pencil)
                    .frame(width: PolkaSize.placeSwatch.width)
            } else {
                PolkaPlaceSwatch()
            }
            Text(session.title(of: entry))
                .polkaText(entry.name == nil ? PolkaType.label : PolkaType.handMark)
                .foregroundStyle(entry.name == nil ? PolkaColor.ink : PolkaColor.pencil)
                .lineLimit(1)
            Spacer(minLength: PolkaSpace.sm)
            VStack(alignment: .trailing, spacing: PolkaSpace.xs) {
                Text(session.time(of: entry)).polkaText(PolkaType.caption).monospacedDigit()
                if let end = entry.endMs {
                    Text(text.format("polkaRecording.saved.length", SourceLayers.duration(end - entry.startMs)))
                        .polkaText(PolkaType.small).monospacedDigit()
                }
            }
            .foregroundStyle(PolkaColor.textMuted)
            .fixedSize()
        }
        .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
    }

    /// The button at the row's end (B-148: «Отрезок «тема»: переименовать или удалить») and what it opens.
    private var more: some View {
        Button { menuOpen = true } label: {
            PolkaIcon(.more).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper))
        .accessibilityLabel(text.format("polkaRecording.saved.more.\(kind)", session.called(entry)))
        .polkaPopover(isPresented: $menuOpen) {
            VStack(alignment: .leading, spacing: 0) {
                PolkaMoreItem(title: renameTitle, close: { menuOpen = false }, action: rename)
                PolkaMoreItem(title: removeTitle, close: { menuOpen = false }, action: remove)
            }
            .frame(width: PolkaSize.panelWidth)
        }
    }

    private func rename() {
        session.naming = .entry(entry)
    }

    private func remove() {
        session.remove(entry)
    }
}

/// «Отрезки записи» in the panel's place: its icon, the row that counts what is kept (B-148: «о записи», «4 отрезка»,
/// and the marks beside them), and at its foot «Сохранить выделенное как отрезок», which waits for a segment with both
/// ends that is not saved yet and says what it waits for.
struct PolkaRecordingSegmentsPanelHost: View {
    @ObservedObject var session: PolkaRecordingSession
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void

    var body: some View {
        let text = session.text
        PolkaPiecePanelHost(layout: layout, title: text["polkaRecording.saved"], icon: .list, place: kept, text: text,
                            close: close, resize: resize) {
            PolkaRecordingSegmentsPanel(session: session)
        } footer: {
            Button(action: session.askToSave) {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaIcon(.plus)
                    Text(text["polkaRecording.saved.save"])
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.main))
            .polkaUnavailable(session.cannotSave)
            .accessibilityIdentifier("ml-segments-save")
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
            .background(PolkaColor.paper)
            .overlay(alignment: .top) { PolkaRule() }
        }
    }

    /// How many segments and marks are kept; no row while there are none.
    private var kept: PolkaPanelPlace? {
        guard let work = session.settings.work, !work.segments.isEmpty else { return nil }
        let text = session.text
        return PolkaPanelPlace(about: text["polkaRecording.sound.about"], name: text.count("polkaRecording.saved.count", work.segmentCount),
                               handwritten: false, bars: work.markCount > 0 ? text.count("polkaRecording.saved.marks", work.markCount) : "")
    }
}

/// The name of a saved segment or a mark asked for, over the screen (the library's dialog of a name, as «Свой темп»
/// stands over the notes): of a segment being saved, at once (B-148, «Сохранить выделенное как отрезок»), or of an
/// entry kept. The name may be left empty: a segment is saved without one, and an emptied name is taken off.
struct PolkaRecordingNaming: View {
    @ObservedObject var session: PolkaRecordingSession
    let naming: PolkaRecordingSession.Naming

    var body: some View {
        let text = session.text
        let words = words(text)
        PolkaLibraryNameDialog(title: words.title, placeholder: words.field, action: words.action, text: text, line: words.line,
                               initial: words.name, mayBeEmpty: true, save: { session.name(naming, $0) }, close: { session.naming = nil })
    }

    private func words(_ text: UIText) -> (title: String, field: String, action: String, line: String, name: String) {
        switch naming {
        case .saving(let stretch):
            let span = text.format("polkaRecording.span", SourceLayers.duration(stretch.lowerBound), SourceLayers.duration(stretch.upperBound))
            return (text["polkaRecording.saved.dialog.save"], text["polkaRecording.saved.dialog.field.segment"],
                    text["polkaRecording.saved.dialog.save"], text.format("polkaRecording.saved.dialog.line.segment", span), "")
        case .entry(let entry):
            let kind = entry.isMark ? "mark" : "segment"
            let field = text["polkaRecording.saved.dialog.field.\(kind)"]
            return (field, field, text["polkaRecording.saved.dialog.keep"],
                    text.format("polkaRecording.saved.dialog.line.\(kind)", session.time(of: entry)), entry.name ?? "")
        }
    }
}
