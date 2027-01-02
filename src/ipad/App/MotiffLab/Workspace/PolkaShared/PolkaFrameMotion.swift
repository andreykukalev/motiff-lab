import SwiftUI

/// How a page of notes came from one room to another: what of it was at (x, y) is at (x * scale + move.x, y * scale + move.y) now.
struct PolkaPageMove: Equatable {
    var scale: CGFloat
    var move: CGPoint

    init(scale: CGFloat, move: CGPoint) { (self.scale, self.move) = (scale, move) }

    /// How `before` came to stand at `after`; nil where one of them is nothing.
    init?(from before: CGRect, to after: CGRect) {
        guard before.height > 0, after.height > 0 else { return nil }
        scale = after.height / before.height
        move = CGPoint(x: after.minX - before.minX * scale, y: after.minY - before.minY * scale)
    }

    /// The same way told in the room a view stands in, at `before` and then at `after`, of one told in the view.
    func inRoom(from before: CGPoint, to after: CGPoint) -> PolkaPageMove {
        PolkaPageMove(scale: scale, move: CGPoint(x: move.x + after.x - scale * before.x, y: move.y + after.y - scale * before.y))
    }
}

/// The view of a page of notes the frame gives another room, and how its page stands before and after.
@MainActor
protocol PolkaCarriedNotes: Sendable {
    var view: UIView { get }
    /// The view gets another room next: notes where the page stands.
    func leave()
    /// How the page came, once it is laid out in the room given since `leave`; nil: it cannot be told.
    func arrive() async -> PolkaPageMove?
}

/// The one motion of a piece screen's parts (kit rules, «Движение», 30.12; behavior.ru.md, part 10; canvas TL-04): the panel at the side, the
/// bars and the notes go together, `motion.panel` along the kit's curve, begun in one frame and ended in one. The notes are never laid
/// out on the way. As their room is another, a picture of them as they were lies over them, they are laid out under it once and tell how
/// their page came (`PolkaCarriedNotes`); then everything goes at once, the picture and the live notes as one page (`PolkaPageMove`), the
/// picture fading over them. Turned back half-way all of it goes back from where it is, the notes laid out as before only at the end,
/// under the picture that shows them so. With «Уменьшение движения», and as the screen itself is another (a turn of the iPad), it is all
/// there at once. PolkaPieceFrame says what is wanted (`go`) and draws what this tells.
@MainActor
final class PolkaFrameMotion: ObservableObject {
    /// The content's place: beside a panel, or, with the panels away, a PDF's whole screen and the notes' `tall` one.
    struct Room: Equatable {
        var beside = false
        var filled = false
        /// Notes with the panels away: they have the room of the piece's line and the shelf too, a page of them the top bar's as well.
        var tall = false
        /// What the plaque of a take takes of the content's top (PolkaFramePlaque).
        var lowered: CGFloat = 0
        /// What stands at the content's foot takes of it (PolkaFrameFoot).
        var foot: CGFloat = 0
        /// The finger holds that one's edge: the notes are laid out under it too and carried (`PolkaFrameFoot.Held`).
        var held = false
    }

    /// What of the frame is seen.
    struct Shape: Equatable {
        var room: Room
        /// The open panel is in its place.
        var panel: Bool
        /// What stands at the content's foot is in its place.
        var foot = false
        /// The top bar, the piece's line and the shelf are in theirs.
        var bars: Bool
    }

    /// The notes as they were, over the notes as they are.
    struct Carried {
        let picture: UIView
        /// Where the picture was taken, in the room, and the safe area over the room then: the status bar goes and comes with the bars.
        let place: CGRect
        let safeTop: CGFloat
        /// The room it shows, which the notes can go back to; nil: it was taken on the way.
        let from: Room?
        var move: PolkaPageMove?
    }

    private enum Stage { case rest, waits, moves, settles }

    /// What is seen, on its way with the motion; nil until the screen is first laid out.
    @Published private(set) var seen: Shape?
    /// The room the content is laid out in, at once.
    @Published private(set) var laid: Room?
    @Published private(set) var carried: Carried?
    /// How far the notes came from the picture's room to their own: 0 to 1.
    @Published private(set) var way: CGFloat = 1
    /// The panel is on the screen or on its way out, though it may be closed already.
    @Published private(set) var holdsPanel = false
    /// The same of what stands at the foot.
    @Published private(set) var holdsFoot = false
    /// The content's room on the screen, for where the notes stand in it.
    weak var place: UIView?

    /// The panel and the bars wait this long at most for the notes' page, then go without it: a panel's budget (docs/performance.md).
    static let patience: Duration = .milliseconds(150)
    /// A frame of the screen.
    static let frame: Duration = .milliseconds(17)

    /// Where the finger holds the foot's edge, which is drawn there as it is let go too, until `footStands`. Not published: under the finger the frame is
    /// drawn by what holds it.
    var footHeld: CGFloat?
    private var wanted: Shape?
    private var stage = Stage.rest
    /// Which run and which wait is the last begun: the ends of those before are nobody's.
    private var runs = 0
    private var waits = 0

    /// The frame is to be seen as `shape`: goes there from where it is; `still`: is there at once. `picture`: the content as it is on the
    /// screen now (`Carried.from` is this motion's to tell); `notes`: the notes in it, if it is a page of them.
    func go(to shape: Shape, still: Bool, notes: PolkaCarriedNotes?, picture: (_ of: Room?) -> Carried?) {
        wanted = shape
        guard let laid, !still else { return stand(at: shape) }
        if shape.panel { holdsPanel = true }
        if shape.foot { holdsFoot = true }
        if shape.room == laid {
            switch stage {
            case .rest, .settles: run()
            case .waits: break
            case .moves: run(way: 1) { $0.end() }
            }
        } else if stage == .waits || stage == .moves, carried?.from == shape.room {
            // The page laid out meanwhile is not waited for any more.
            waits += 1
            stage = .moves
            run(way: 0) { $0.settle(notes) }
        } else if stage == .waits || stage == .settles, let shown = carried {
            // The picture is what is seen still, the page under it on its way to another room.
            carry(shown, to: shape.room, nil)
        } else if let taken = picture(stage == .rest ? laid : nil) {
            carry(taken, to: shape.room, notes)
        } else {
            stand(at: shape)
        }
    }

    /// What stands at the foot is `height` high now, left so by the finger or in another room: from there it goes.
    func footStands(_ height: CGFloat) {
        footHeld = nil
        seen?.room.foot = height
    }

    private func stand(at shape: Shape) {
        runs += 1
        waits += 1
        (stage, carried, way, laid, seen, holdsPanel, holdsFoot) = (.rest, nil, 1, shape.room, shape, shape.panel, shape.foot)
    }

    /// Lays the notes out in `room` under the picture, and goes once their page is there.
    private func carry(_ picture: Carried, to room: Room, _ notes: PolkaCarriedNotes?) {
        // A page on its way, or as a finger left it, tells nothing of where it is seen; the latter is waited for all the same.
        let tells = picture.from != nil, notes = tells || laid?.held == true ? notes : nil
        runs += 1
        stage = .waits
        carried = picture
        carried?.move = nil
        way = 0
        layOut(in: room, notes) { motion, move in
            motion.carried?.move = tells ? move : nil
            motion.stage = .moves
            motion.run(way: 1) { $0.end() }
        }
    }

    /// Back where the picture shows the notes: laid out so under it, then it goes.
    private func settle(_ notes: PolkaCarriedNotes?) {
        guard let from = carried?.from else { return end() }
        stage = .settles
        carried?.move = nil
        layOut(in: from, notes) { motion, _ in motion.end() }
    }

    private func end() {
        (stage, carried, way) = (.rest, nil, 1)
    }

    /// Lays the content out in `room` at once; `then`, when it is on the screen, with how the page came there.
    private func layOut(in room: Room, _ notes: PolkaCarriedNotes?, then: @escaping @MainActor @Sendable (PolkaFrameMotion, PolkaPageMove?) -> Void) {
        waits += 1
        let mine = waits
        let arrived: @MainActor @Sendable (PolkaPageMove?) -> Void = { [weak self] move in
            guard let self, mine == self.waits else { return }
            self.waits += 1
            then(self, move)
        }
        let before = origin(of: notes), top = safeTop
        notes?.leave()
        laid = room
        // Not before the picture is drawn over the notes: what has not been seen at its beginning does not go, it jumps.
        let drawn = ContinuousClock.now + Self.frame
        Task { [weak self] in
            let move = await notes?.arrive()
            try? await Task.sleep(until: drawn)
            guard let self else { return }
            // Where the room itself went with the safe area, its picture did not.
            arrived(move?.inRoom(from: CGPoint(x: before.x, y: before.y + top - self.safeTop), to: self.origin(of: notes)))
        }
        Task {
            try? await Task.sleep(for: Self.patience)
            arrived(nil)
        }
    }

    private var safeTop: CGFloat { place?.window?.safeAreaInsets.top ?? 0 }

    /// The notes at rest in the room `from`, else whatever is seen at `place`, as it is on the screen now.
    func picture(of notes: PolkaCarriedNotes?, at place: CGRect, safeTop: CGFloat, from: Room?) -> Carried? {
        guard let mark = self.place, let window = mark.window else { return nil }
        if from != nil, let notes, let picture = notes.view.snapshotView(afterScreenUpdates: false) {
            return Carried(picture: picture, place: notes.view.convert(notes.view.bounds, to: mark), safeTop: safeTop, from: from)
        }
        return window.resizableSnapshotView(from: mark.convert(place, to: window), afterScreenUpdates: false, withCapInsets: .zero)
            .map { Carried(picture: $0, place: place, safeTop: safeTop, from: from) }
    }

    private func origin(of notes: PolkaCarriedNotes?) -> CGPoint {
        guard let notes, let place else { return .zero }
        return notes.view.convert(notes.view.bounds.origin, to: place)
    }

    /// Everything goes to what is `wanted` in one animation, the notes to `way` of theirs; `then`, unless something else was wanted meanwhile.
    private func run(way: CGFloat? = nil, then: @escaping @MainActor (PolkaFrameMotion) -> Void = { _ in }) {
        runs += 1
        let mine = runs
        withAnimation(PolkaMotion.panelMove, completionCriteria: .logicallyComplete) {
            seen = wanted
            if let way { self.way = way }
        } completion: { [weak self] in
            guard let self, mine == self.runs else { return }
            self.holdsPanel = self.wanted?.panel ?? false
            self.holdsFoot = self.wanted?.foot ?? false
            then(self)
        }
    }
}

/// The content in its room, live over the ground and on its way with its picture over it (PolkaFrameMotion).
struct PolkaCarriedContent<Content: View>: View {
    @ObservedObject var motion: PolkaFrameMotion
    let room: CGSize
    let safeTop: CGFloat
    /// What is seen where neither the notes nor their picture reach on the way.
    let ground: Color
    let content: Content

    var body: some View {
        ZStack(alignment: .topLeading) {
            content.modifier(PolkaOnItsWay(way: motion.way, move: motion.carried?.move, live: true))
            if let carried = motion.carried {
                PolkaPicture(picture: carried.picture)
                    .id(ObjectIdentifier(carried.picture))
                    .frame(width: carried.place.width, height: carried.place.height)
                    .offset(x: carried.place.minX, y: carried.place.minY + carried.safeTop - safeTop)
                    .frame(width: room.width, height: room.height, alignment: .topLeading)
                    .modifier(PolkaOnItsWay(way: motion.way, move: carried.move, live: false))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
        .background {
            ground
            PolkaRoomMark(motion: motion)
        }
    }
}

/// One of the two layers of a page on its way: the picture from where the page was, the live page to where it is, `way` of the `move`. Both
/// are at one place of the screen at every moment, so the page is one.
struct PolkaOnItsWay: ViewModifier, Animatable {
    var way: CGFloat
    let move: PolkaPageMove?
    let live: Bool

    nonisolated var animatableData: CGFloat {
        get { way }
        set { way = newValue }
    }

    /// Where a layer is at `way` of the `move`, by the room's top left corner.
    nonisolated static func at(_ way: CGFloat, of move: PolkaPageMove?, live: Bool) -> PolkaPageMove {
        guard let move else { return PolkaPageMove(scale: 1, move: .zero) }
        let scale = 1 + (move.scale - 1) * way
        let to = CGPoint(x: move.move.x * way, y: move.move.y * way)
        guard live else { return PolkaPageMove(scale: scale, move: to) }
        let own = scale / move.scale
        return PolkaPageMove(scale: own, move: CGPoint(x: to.x - move.move.x * own, y: to.y - move.move.y * own))
    }

    func body(content: Content) -> some View {
        let at = Self.at(way, of: move, live: live)
        content
            .scaleEffect(at.scale, anchor: .topLeading)
            .offset(x: at.move.x, y: at.move.y)
            .opacity(live ? 1 : 1 - way)
    }
}

extension View {
    /// The content carried under the finger (`PolkaFrameFoot.Held.notes`); nil: it stands.
    func polkaHeld(_ move: PolkaPageMove?) -> some View {
        scaleEffect(move?.scale ?? 1, anchor: .topLeading).offset(x: move?.move.x ?? 0, y: move?.move.y ?? 0)
    }
}

/// Lies in the content's room, for where in it the notes stand (`PolkaFrameMotion.place`).
private struct PolkaRoomMark: UIViewRepresentable {
    let motion: PolkaFrameMotion

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        motion.place = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

/// A picture of a view that UIKit took (`snapshotView`), in SwiftUI.
private struct PolkaPicture: UIViewRepresentable {
    let picture: UIView

    func makeUIView(context: Context) -> UIView { picture }

    func updateUIView(_ view: UIView, context: Context) {}
}
