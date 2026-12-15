import SwiftUI

// The metronome's views (the old interface, v2.0 stage 0, docs/v20-kept-layer.md): its pill and the hold on its button.
// The metronome itself, its rules and its sound, are Metronome.swift.

/// The metronome's pill (the web app's `.metronome-pill`): start and stop, slower, the tempo tapped in time on its number,
/// faster, the beats to the bar and a dot for each beat, the one sounding now filled and the first a little larger. Since
/// v1.7 e-2 it lies on the PDF view's bottom shelf in the metronome's place while it is open, the shelf's surface its own,
/// every control a fingertip (`itemReach`).
struct MetronomePill: View {
    @ObservedObject var metronome: Metronome
    let text: UIText
    let close: () -> Void

    var body: some View {
        // Where the shelf is narrower than the pill (a narrow Split View), it scrolls sideways rather than run off the
        // screen's edges, as the bar's actions do (TopBar, E-pdf-3).
        ViewThatFits(in: .horizontal) {
            controls
            ScrollView(.horizontal, showsIndicators: false) { controls }
        }
        .frame(height: CGFloat.ds("h-touch"))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["metronome.label"])
    }

    private var controls: some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            Button {
                metronome.toggle()
            } label: {
                Icon(name: metronome.running ? "pause" : "playf")
                    .foregroundStyle(Color.ds("on-accent"))
                    .frame(width: 40, height: 40)
                    .background(Color.ds("accent"), in: Circle())
                    // A fingertip to touch, the disc as it is (spec score-reading §3.2), as the notes' Play.
                    .frame(minWidth: CGFloat.ds("h-touch"), minHeight: CGFloat.ds("h-touch"))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(metronome.running ? text["metronome.stop"] : text["metronome.start"])
            Button("−") { metronome.slower() }
                .buttonStyle(DSItemStyle())
                .buttonRepeatBehavior(.enabled)
                .disabled(metronome.bpm <= Metronome.minBpm)
                .accessibilityLabel(text["metronome.slower"])
            Button {
                metronome.tap()
            } label: {
                HStack(spacing: 4) {
                    Text(String(metronome.bpm)).monospacedDigit()
                    Text(text["metronome.bpm"]).foregroundStyle(Color.ds("ink-2"))
                }
            }
            .buttonStyle(DSItemStyle())
            .accessibilityLabel(text.format("metronome.tempoLabel", String(metronome.bpm)))
            .accessibilityHint(text["metronome.tapHint"])
            Button("+") { metronome.faster() }
                .buttonStyle(DSItemStyle())
                .buttonRepeatBehavior(.enabled)
                .disabled(metronome.bpm >= Metronome.maxBpm)
                .accessibilityLabel(text["metronome.faster"])
            Rectangle().fill(Color.ds("hairline")).frame(width: 1, height: 22).padding(.horizontal, 2)
            Button {
                metronome.nextBeats()
            } label: {
                HStack(spacing: 4) {
                    Text(String(metronome.beats)).monospacedDigit()
                    Text(text["metronome.beatsShort"])
                }
            }
            .buttonStyle(DSItemStyle())
            .accessibilityLabel(text.format("metronome.beatsLabel", String(metronome.beats)))
            .accessibilityHint(text["metronome.beatsHint"])
            HStack(spacing: 6) {
                ForEach(0..<metronome.beats, id: \.self) { index in
                    let size: CGFloat = index == 0 ? 10 : 8
                    Circle()
                        .fill(index == metronome.beat ? Color.ds("accent") : Color.clear)
                        .overlay(Circle().strokeBorder(index == metronome.beat ? Color.ds("accent") : Color.ds("ink-3"), lineWidth: 1.5))
                        .frame(width: size, height: size)
                }
            }
            .padding(.horizontal, CGFloat.ds("s-2"))
            .accessibilityHidden(true)
            Button(action: close) {
                Icon(name: "close").frame(width: 32, height: 32)
            }
            .buttonStyle(BarActionStyle())
            .accessibilityLabel(text["metronome.close"])
        }
    }
}


/// The metronome's button, on the bottom shelf of the notes and of the PDF view (#521 section 15, v1.7 e-2): a tap starts or stops it at
/// once; held for a moment, it shows the tempo over the button, and a slide up or right makes it faster, down or left
/// slower, one beat a minute each `s-1`; letting go keeps that tempo for the piece. A finger or the Pencil alike, and
/// VoiceOver's swipe up and down. The tap is the button's own for VoiceOver, so the button keeps its trait and label.
struct MetronomeHold: ViewModifier {
    @ObservedObject var metronome: Metronome
    let text: UIText
    let toggle: () -> Void
    /// How far the finger slid since the hold, or nil while the button is not held.
    @GestureState private var held: CGSize?

    private var step: CGFloat { CGFloat.ds("s-1") }

    private var hold: some Gesture {
        LongPressGesture(minimumDuration: MetronomeTempo.holdSeconds)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .updating($held) { value, state, _ in
                if case .second(true, let drag) = value { state = drag?.translation ?? .zero }
            }
            .onEnded { value in
                guard case .second(true, let drag?) = value else { return }
                let bpm = MetronomeTempo.dragged(from: metronome.bpm, by: drag.translation, step: step)
                if bpm != metronome.bpm { metronome.change(bpm: bpm, beats: metronome.beats) }
            }
    }

    func body(content: Content) -> some View {
        content
            .highPriorityGesture(hold.exclusively(before: TapGesture().onEnded { toggle() }))
            .overlay(alignment: .top) {
                if let held {
                    Text(verbatim: "\(metronome.note) = \(MetronomeTempo.dragged(from: metronome.bpm, by: held, step: step))")
                        .dsType(.label)
                        .monospacedDigit()
                        .foregroundStyle(Color.ds("ink"))
                        .fixedSize()
                        .padding(.horizontal, CGFloat.ds("s-3"))
                        .padding(.vertical, CGFloat.ds("s-2"))
                        .modifier(FloatingSurface(shadow: "shadow-pill", opacity: 0.92))
                        .alignmentGuide(.top) { $0[.bottom] + CGFloat.ds("s-2") }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .animation(.ds("t-fast"), value: held == nil)
            .accessibilityValue(text.format("metronome.tempoValue", String(metronome.bpm)))
            .accessibilityHint(text["metronome.holdHint"])
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: metronome.faster()
                case .decrement: metronome.slower()
                @unknown default: break
                }
            }
    }
}
