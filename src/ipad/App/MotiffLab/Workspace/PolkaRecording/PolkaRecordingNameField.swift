import SwiftUI

/// The name of a bookmark typed at its place (canvas ZV-32): its number and the field stand over its start in the wave, over the keyboard
/// where that would cover them. The check, the keyboard's «Готово» and a touch beside the field end it; with nothing typed the bookmark
/// stays without a name.
struct PolkaRecordingNameField: View {
    let session: PolkaRecordingSession
    let entry: RecordingWorkAnswer.Segment
    @ObservedObject private var sheet: PolkaRecordingSheet
    /// The wave goes on to the bookmark's row as it is chosen, and the field with it.
    @ObservedObject private var scrolling: PolkaScrollWatch
    @State private var name: String
    @FocusState private var focused: Bool

    init(session: PolkaRecordingSession, entry: RecordingWorkAnswer.Segment) {
        self.session = session
        self.entry = entry
        sheet = session.sheet
        scrolling = session.sheet.scrolling
        _name = State(initialValue: entry.name ?? "")
    }

    var body: some View {
        GeometryReader { proxy in
            let width = min(PolkaRecordMeasure.nameWidth, proxy.size.width)
            let at = sheet.layout.stands(over: entry.startMs..<max(entry.endMs ?? entry.startMs, entry.startMs),
                                         width: width, height: PolkaRecordMeasure.signsRise)
            let lowest = proxy.size.height - PolkaRecordMeasure.nameHeight - PolkaSpace.sm
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).onTapGesture(perform: done).accessibilityHidden(true)
                field
                    .frame(width: width, height: PolkaRecordMeasure.nameHeight)
                    .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.cue) }
                    .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.controlBorderWidth).allowsHitTesting(false) }
                    .offset(x: at.x, y: min(max(PolkaSize.topbar + at.y - sheet.offset, PolkaSize.topbar + PolkaSpace.xs), lowest))
            }
        }
        .onAppear { focused = true }
        .onChange(of: focused) { _, now in if !now { done() } }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: PolkaRecordMeasure.buttonRadius) }

    private var field: some View {
        let text = session.text
        let number = session.bookmarks.number(of: entry)
        return HStack(spacing: PolkaSpace.sm) {
            Text(String(number)).polkaText(PolkaType.handPlace).foregroundStyle(PolkaColor.pencil).accessibilityHidden(true)
            TextField("", text: $name, prompt: Text(text["polkaRecording.bookmark.name"]).font(PolkaType.body.sized(PolkaRecordMeasure.word).font)
                .foregroundStyle(PolkaColor.textMuted))
                .polkaText(PolkaType.handMark)
                .foregroundStyle(PolkaColor.pencil)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(done)
                .accessibilityLabel(text.format("polkaRecording.bookmark.name.spoken", String(number)))
                .accessibilityIdentifier("ml-recording-name")
            Button(action: done) {
                PolkaIcon(.check, size: PolkaRecordMeasure.iconLoop).frame(width: PolkaRecordMeasure.nameDone, height: PolkaRecordMeasure.nameHeight)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRecordMeasure.buttonRadius))
            .accessibilityLabel(text["polkaRecording.bookmark.name.done"])
        }
        .padding(.leading, PolkaSpace.lg)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, done)
    }

    private func done() {
        session.bookmarks.name(name)
    }
}
