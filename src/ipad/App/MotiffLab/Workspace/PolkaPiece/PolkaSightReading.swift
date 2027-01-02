import SwiftUI

/// «Игра с листа» (canvas B-27, PD-14; ADR 0036's concert mode, page-concert.ts), over the notes and over a PDF: only the
/// pages and the musician's own marks over the whole screen. A cover over them takes every touch, so nothing is chosen,
/// marked or zoomed: a tap on the left half turns back and on the right half forward, a swipe across the same, the keys and
/// pedals as ever (the pages' view keeps the keyboard, and Esc or Cmd+. leaves: `TurningWebView`, `BarPdfView`). The exit
/// slider at the top's middle (kit «Игра с листа: выход сдвигом», D-01…D-03), slid to its end, leaves; the page in view is
/// at the bottom. VoiceOver has the cover as one element whose actions turn the pages and leave, the escape leaving too, and
/// the slider as a button that leaves.
struct PolkaSightReading<Number: View>: View {
    let text: UIText
    /// What the cover lies on, and the pages in view and what comes after the last, for VoiceOver.
    let pages: any PolkaPagesAtSight
    let spoken: String
    let atEnd: Bool
    /// The slider's way from the top.
    var top = PolkaSize.exitSliderTop
    let turn: (_ by: Int) -> Void
    let leave: () -> Void
    /// The pages in view, at the foot.
    @ViewBuilder let number: Number
    /// The pages of a piece of the stack that came in its turn stand where it is read from.
    @State private var stands = false
    @Environment(\.polkaSightInTurn) private var inTurn
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let waits = !stands && inTurn?.end(of: pages.piece) != nil
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in turn(tap.location.x < proxy.size.width / 2 ? -1 : 1) })
                .simultaneousGesture(DragGesture().onEnded { drag in swiped(drag.translation) })
        }
        .background {
            if waits { PolkaColor.page.ignoresSafeArea().transition(.asymmetric(insertion: .identity, removal: .opacity)) }
        }
        .animation(still ? nil : .easeOut(duration: PolkaMotion.popover), value: waits)
        .overlay(alignment: .bottom) {
            number.opacity(waits ? 0 : 1).accessibilityHidden(true)
        }
        .modifier(PolkaSightArrival(pages: pages, stands: $stands))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaPiece.sightReading"])
        .accessibilityValue([spoken, PolkaSightFoot.next(inTurn, atEnd: atEnd).map { text["polkaPiece.sightReading.next"] + " " + $0 }].compactMap { $0 }.joined(separator: ", "))
        .accessibilityActions {
            Button(text["pageView.next"]) { turn(1) }
            Button(text["pageView.previous"]) { turn(-1) }
            Button(text["polkaPiece.sightReading.leave"], action: leave)
        }
        .accessibilityAction(.escape, leave)
        // After the cover's element, so the slider is an element of its own (Switch Control reaches it).
        .overlay(alignment: .top) {
            PolkaExitSlider(name: text["polkaPiece.sightReading.leave"], slide: text["polkaPiece.sightReading.slide"],
                            release: text["polkaPiece.sightReading.release"], leave: leave)
                .padding(.top, top)
        }
    }

    /// A swipe across turns: to the left forward, to the right back; one mostly up or down does nothing.
    private func swiped(_ move: CGSize) {
        guard abs(move.width) > abs(move.height), abs(move.width) >= PolkaSize.touchMin else { return }
        turn(move.width < 0 ? 1 : -1)
    }
}

/// Sight-reading over the notes, whose page in view is said under them (`PolkaSightPages`).
struct PolkaNotesSightReading: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController

    init(session: PolkaPieceSession) {
        self.session = session
        score = session.score
    }

    var body: some View {
        PolkaSightReading(text: session.text, pages: session, spoken: session.sightReadingPages, atEnd: score.pages.atEnd,
                          turn: { session.turn($0) }, leave: session.endSightReading) {
            EmptyView()
        }
    }
}

/// The notes while they are read at sight (`on`; canvas D-01), between the exit slider, which has paper of its own over them
/// (E-sight-7), and the page in view, said on the paper under them: they end above its words, at any text size (E-sight-5).
/// So neither lies on them.
struct PolkaSightPages: ViewModifier {
    let session: PolkaPieceSession
    let on: Bool
    @ObservedObject private var score: ScoreController

    init(session: PolkaPieceSession, on: Bool) {
        self.session = session
        self.on = on
        score = session.score
    }

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            content.padding(.top, on ? PolkaExitSlider.room : 0)
            if on {
                PolkaSightFoot(text: session.text, pages: Text(session.sightReadingPages), atEnd: score.pages.atEnd)
                    .polkaText(PolkaType.caption)
                    .padding(.horizontal, PolkaSpace.md)
                    .padding(.bottom, PolkaSpace.sm)
                    .polkaOnPage()
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Sight-reading of a PDF's pages (canvas PD-14), which take the screen between the slider, where it is over the notes, and the
/// numbers of the pages in view: neither covers a note, however near its edges a page is printed (`clear`; E-sight-6). The
/// numbers are on a plate as white as the page, in the dark theme too.
struct PolkaPdfSightReading: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    /// The numbers' height as laid out, for the room the pages leave them.
    @Binding var numberHeight: CGFloat

    /// What the pages leave to the slider, under the safe area, and to numbers `number` high.
    static func clear(number: CGFloat) -> EdgeInsets {
        EdgeInsets(top: PolkaExitSlider.room, leading: 0, bottom: number + PolkaSpace.sm, trailing: 0)
    }

    var body: some View {
        // The kit's way from the top is counted under the safe area, which has no height while the status bar is hidden:
        // iPadOS 26 takes a drag that begins in the top 30 points for one of the app's window (E-sight-4).
        GeometryReader { screen in
            PolkaSightReading(text: session.text, pages: session, spoken: PolkaPdfShelf.spoken(pdf, session.text), atEnd: pdf.atEnd,
                              top: screen.safeAreaInsets.top + PolkaSize.exitSliderTop,
                              turn: { pdf.turn($0) }, leave: session.endSightReading) {
                PolkaSightFoot(text: session.text, pages: Text(PolkaPdfSession.numbers(first: pdf.page, last: pdf.lastPage) + " " + session.text.format("polkaPdf.of", String(pdf.pageCount))),
                               atEnd: pdf.atEnd)
                    .polkaText(PolkaType.pageNumber)
                    .monospacedDigit()
                    .padding(.horizontal, PolkaSpace.sm)
                    .frame(minHeight: PolkaPdfMeasure.sightNumber)
                    .background(PolkaColor.page, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
                    .environment(\.colorScheme, .light)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { numberHeight = $0 }
                    .padding(.bottom, PolkaSpace.sm)
            }
            .ignoresSafeArea()
        }
    }
}
