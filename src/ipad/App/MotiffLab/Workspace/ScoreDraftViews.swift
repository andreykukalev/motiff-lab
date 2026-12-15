import SwiftUI

/// A draft's view and its приёмы on the score's screen (v1.1, ADR 0034 section 9 step 6; spec «Экран (iPad)»): the card of
/// the number tapped, the pill of the assembly under the bar, the toast of the step just taken, and the screen that shows
/// the draft over the piece and opens it again in its place after each step. A step goes to the piece the draft belongs to
/// (`owner`, its Sources: music-core's `drafts.*`, saved there at once); the notes it came from never change.

/// The card at a приём's number tapped (ds.css `.menu` surface, as a version marker's popover): its number and bar, its kind
/// as the engine read it, how sure that is, «▶ Как в нотах» and «▶ Как на записи», «Взять везде · N», «Только здесь»,
/// «Оставить», and one hand from its variant, each only where music-core takes it (`Spot.offer`), since v1.2 «Не тот
/// такт? Сопоставить…» (`DraftAnchorMatch`, an anchor), and since v1.4 «Перенести приём…» (`DraftCarryMenu`). A tap
/// elsewhere puts it away; once a step is taken the draft's view opens again at the occurrence (`reopen`).
struct DraftTechniqueCard: View {
    @ObservedObject var score: ScoreController
    @ObservedObject var model: DraftTechniquesModel
    let player: Player
    @ObservedObject var owner: SourcesController
    let text: UIText
    /// What the screen's own controls cover at the top and the bottom (`DraftCardAtMark`).
    let covered: EdgeInsets
    let reopen: ((Landing) async -> Void)?
    /// Why the last step was not taken: in the card's own words, or music-core's for a приём carried (v1.4).
    @State private var refusal: String?
    /// «Сопоставить…» tapped: the variant's bars show to pick the one that sounds here.
    @State private var matching = false

    var body: some View {
        if let pick = model.picked, let at = pick.at {
            DraftCardAtMark(at: at, mark: score.markHeight, covered: covered, close: { model.closeCard() }) { card(pick.spot) }
                .onChange(of: pick.spot) { _, _ in
                    refusal = nil
                    matching = false
                }
        }
    }

    private func card(_ spot: DraftTechniquesModel.Spot) -> some View {
        let offer = spot.offer
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text.format("drafts.techniqueAt", String(spot.technique.number), String(spot.occurrence.firstBar))).overline()
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(spot.technique.label).dsType(.label).foregroundStyle(Color.ds("ink"))
                // The kind is the engine's reading of the difference, never a fact (CLAUDE.md).
                Tag(text: text["drafts.inferred"], kind: .assumed)
            }
            Text(DraftTechniquesModel.status(spot, text)).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            HStack(spacing: CGFloat.ds("s-2")) {
                hear(spot, variant: false, "drafts.asInNotes")
                // «Как на записи» where the variant was heard from a recording, else its own notes «Как в варианте».
                hear(spot, variant: true, score.recordingHeard(spot) != nil ? "drafts.asOnRecording" : "drafts.asInVariant")
            }
            HStack(spacing: CGFloat.ds("s-2")) {
                Button(text.format("drafts.takeEverywhere", String(offer.everywhere))) { act { await owner.take(spot, here: false) } }
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                Button(text["drafts.takeHere"]) { act { await owner.take(spot, here: true) } }
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                Button(text["drafts.leaveButton"]) { act { await owner.leave(spot) } }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
            }
            .disabled(!offer.steps)
            ForEach(["right", "left"], id: \.self) { part in
                Button { act { await owner.takeHand(part, at: spot) } } label: {
                    Label { Text(text[part == "left" ? "drafts.leftFromVariant" : "drafts.rightFromVariant"]) } icon: { Icon(name: "hands", size: CGFloat.ds("icon-s")) }
                }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                .disabled(!offer.hands)
            }
            DraftCarryMenu(spot: spot, owner: owner, text: text) { act(told: true, $0) }
            if matching {
                DraftAnchorMatch(score: score, spot: spot, text: text) { tick in act { await owner.anchor(spot, variantTick: tick) } }
            } else {
                // An anchor holds a bar of the base: none where the base has no bars (an inserted bar).
                Button { matching = true } label: {
                    Label { Text(text["drafts.match"]) } icon: { Icon(name: "check", size: CGFloat.ds("icon-s")) }
                }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                .disabled(spot.heard(variant: false).span.isEmpty)
            }
            if let refusal {
                Text(refusal).dsType(.caption).foregroundStyle(Color.ds("danger")).fixedSize(horizontal: false, vertical: true)
            }
        }
        // A step on its way, or the view opening again after it (`SourcesController.stepping`): the card's steps wait for
        // it, as the place's card's do.
        .disabled(owner.stepping)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(DraftTechniquesModel.title(spot, text))
    }

    private func hear(_ spot: DraftTechniquesModel.Spot, variant: Bool, _ key: String) -> some View {
        Button { score.hearTechnique(spot, variant: variant, pausing: player) } label: {
            Label { Text(text[key]) } icon: { Icon(name: "play", size: CGFloat.ds("icon-s")) }
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        .disabled(!score.canHear(spot, variant: variant))
    }

    /// A step on the draft: taken, the card goes and the draft's view opens again at the occurrence; refused, the card says
    /// it was not taken, in music-core's words when `told` (a приём carried, v1.4). No other step goes until the view has
    /// opened again (`reopening`).
    private func act(told: Bool = false, _ step: @escaping @MainActor () async -> Bool) {
        guard let spot = model.picked?.spot else { return }
        Task {
            let taken = await step()
            guard taken else {
                refusal = owner.refusal(taken, told: told, otherwise: text["drafts.refused"])
                return
            }
            model.closeCard()
            await owner.reopening { await reopen?(.tick(spot.span.lowerBound)) }
        }
    }
}

/// A card at its mark on the page (`at`, the mark's bottom left; `mark`, how high the mark is), on ds.css's `.menu`
/// surface, kept on the screen and clear of what the screen's own controls cover (`covered`, from the top and the bottom:
/// the bar, a draft's pill, the transport pill, a drawer or a sheet): under the mark, or above it where it does not fit
/// under it (v1.4 a-1, answer 14); a tap elsewhere puts it away (`close`). A draft's cards, a version marker's popover and
/// a phrase's mark's menu (ScorePhraseEdits.swift) are each one.
struct DraftCardAtMark<Content: View>: View {
    let at: CGPoint
    let mark: CGFloat
    let covered: EdgeInsets
    let close: @MainActor () -> Void
    @ViewBuilder let content: Content
    /// The card's height as laid out, for where it fits; nil until it is measured, the card not shown before, so it never
    /// shows a frame under the mark before it goes above it.
    @State private var height: CGFloat?

    var body: some View {
        GeometryReader { area in
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).onTapGesture { close() }
                content
                    .padding(CGFloat.ds("s-3"))
                    .frame(width: ScoreScreen.popoverWidth, alignment: .leading)
                    .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
                    .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("hairline")))
                    .dsShadow("shadow-menu")
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    .opacity(height == nil ? 0 : 1)
                    .offset(
                        x: min(max(at.x, CGFloat.ds("s-3")), area.size.width - ScoreScreen.popoverWidth - CGFloat.ds("s-3")),
                        y: Self.top(at: at, mark: mark, card: height ?? 0, within: Self.shown(covered, area: area.size.height))
                    )
            }
        }
    }

    /// The part of the area (`area` high) a card shows whole in: below what covers its top and above what covers its
    /// bottom (`covered`), and at least a margin from its edges.
    static func shown(_ covered: EdgeInsets, area: CGFloat) -> ClosedRange<CGFloat> {
        let margin = CGFloat.ds("s-3")
        let top = max(covered.top, margin)
        return top...max(top, area - max(covered.bottom, margin))
    }

    /// Where the card's top goes: just under the mark (`at`, its bottom left) where the card (`card` high) fits there
    /// within `visible`, else just above the mark (`mark` high) where it fits there; where it fits neither way, as low as
    /// it stays within `visible`, no higher than its top.
    static func top(at: CGPoint, mark: CGFloat, card: CGFloat, within visible: ClosedRange<CGFloat>) -> CGFloat {
        let gap = CGFloat.ds("s-1")
        let below = at.y + gap
        if below + card <= visible.upperBound { return below }
        let above = at.y - mark - gap - card
        if above >= visible.lowerBound { return above }
        return max(visible.lowerBound, min(below, visible.upperBound - card))
    }
}

/// The pill under the bar of a draft's view (spec «Экран (iPad)», «при сборке»), since v1.7 e-1 the top strip's second row,
/// on the strip's surface (`ScoreScreenContent.topStrip`): with приёмы, ‹ › from one occurrence to the next, the current
/// one's name, «▶ Ноты» and «▶ Запись» for it; always «▶ Всё» (the whole draft) and «↻ Место» (its place round and round)
/// by the one playback model and, since v1.14 (plan item 3), «▶ Как было» and «▶ Как стало» of that place; «Карта» (the
/// draft's map) and «Полка · N» (its shelf, on the map), each in the row only once there is something to show (v1.14 plan
/// item 4, `DraftOnRequest`), else in «Ещё ▾», one touch away; with приёмы «Скрыть номера», which leaves the score to
/// practise on (the numbers, the card and the stepping put away) with «Показать номера» alone. Where it does not fit, the
/// items show their icons alone, their words for VoiceOver, and «Как было» and «Как стало», whose icons are Play's, go
/// into «Ещё» with their words. Under it, the draft's one first hint (`DraftPlaceHint`).
struct DraftAssemblyPill: View {
    @ObservedObject var score: ScoreController
    @ObservedObject var model: DraftTechniquesModel
    @ObservedObject var player: Player
    let draft: DraftViewAnswer.Draft
    let text: UIText
    @Environment(\.draftMap) private var map

    var body: some View {
        VStack(alignment: .trailing, spacing: CGFloat.ds("s-1")) {
            ViewThatFits(in: .horizontal) {
                pill(compact: false)
                pill(compact: true)
            }
            // E-draft14-10: with the numbers hidden a label opens no card (DRAFT-05), so the hint would point at nothing.
            if !model.numbersHidden {
                DraftPlaceHint(seams: score.seamsModel, text: text)
            }
        }
    }

    /// The place «↻ Место», «Как было» and «Как стало» act on: the one picked, else the one at the playhead.
    private var place: DraftViewAnswer.Place? {
        DraftTechniquesModel.place(among: draft.places, picked: model.picked?.spot, at: player.tick)
    }

    private func pill(compact: Bool) -> some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            if model.numbersHidden {
                word("eye", text["drafts.showNumbers"]) { score.hideTechniqueNumbers(false) }
            } else {
                if !model.spots.isEmpty {
                    assembly(compact: compact)
                    ItemDivider()
                }
                Group {
                    word("play", text["drafts.playAll"], compact: compact) { score.playDraft(on: player) }
                    word("loop", text["drafts.loopPlace"], compact: compact) { Task { await score.loopPlace(on: player) } }
                    // E-draft14-9: with icons alone they would be two more Plays, so they go into «Ещё» with their words.
                    if !compact, let place = place {
                        word("play", text["drafts.asTaken"], hint: text["drafts.asTakenHint"]) { score.hearAsTaken(place) }
                        word("play", text["drafts.asNow"], hint: text["drafts.asNowHint"]) { score.hearNow(place) }
                    }
                }
                .disabled(!player.ready)
                onRequest(compact: compact)
                if !model.spots.isEmpty {
                    ItemDivider()
                    word("eyeoff", text["drafts.hideNumbers"], compact: compact) { score.hideTechniqueNumbers(true) }
                }
            }
        }
        .padding(.horizontal, CGFloat.ds("s-2"))
        .frame(height: CGFloat.ds("h-touch"))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["drafts.pill"])
    }

    /// «Карта» and «Полка · N» where they stand in the row, and «Ещё ▾» with what does not (v1.14 plan item 4): nothing is
    /// gone, each is one touch away.
    @ViewBuilder private func onRequest(compact: Bool) -> some View {
        let mapIn = DraftOnRequest.mapInRow(draft)
        let shelfIn = DraftOnRequest.shelfInRow(draft)
        if let map {
            if mapIn || shelfIn { ItemDivider() }
            if mapIn {
                word("phrases", text["drafts.map"], compact: compact, on: map.wrappedValue == .places) { toggle(.places, map) }
            }
            if shelfIn {
                word("folder", shelfWords, compact: compact, on: map.wrappedValue == .shelf) { toggle(.shelf, map) }
            }
        }
        if compact || (map != nil && !(mapIn && shelfIn)) {
            more(compact: compact, mapIn: mapIn, shelfIn: shelfIn)
        }
    }

    /// «Ещё ▾»: «Карта» and «Полка · 0» while they are not in the row, and, where the row shows icons alone, «Как было»
    /// and «Как стало» with their words. On while the part of the map it holds is open.
    private func more(compact: Bool, mapIn: Bool, shelfIn: Bool) -> some View {
        let open = map?.wrappedValue
        return Menu {
            if compact, let place = place {
                Group {
                    Button { score.hearAsTaken(place) } label: { Label(text["drafts.asTaken"], image: "ic-play") }
                    Button { score.hearNow(place) } label: { Label(text["drafts.asNow"], image: "ic-play") }
                }
                .disabled(!player.ready)
            }
            if let map {
                if !mapIn {
                    Button { toggle(.places, map) } label: { Label(text["drafts.map"], image: "ic-phrases") }
                }
                if !shelfIn {
                    Button { toggle(.shelf, map) } label: { Label(shelfWords, image: "ic-folder") }
                }
            }
        } label: {
            itemLabel("more", text["bar.more"], compact: compact)
        }
        .menuStyle(.button)
        .buttonStyle(DSItemStyle(on: (!mapIn && open == .places) || (!shelfIn && open == .shelf)))
        .accessibilityLabel(text["bar.more"])
    }

    private var shelfWords: String {
        text.format("drafts.shelfCount", String(draft.shelf.count))
    }

    /// The map opened at `part`, or closed when it is open there.
    private func toggle(_ part: DraftMapOpen, _ map: Binding<DraftMapOpen?>) {
        map.wrappedValue = map.wrappedValue == part ? nil : part
    }

    @ViewBuilder private func assembly(compact: Bool) -> some View {
        let current = model.picked?.spot
        stepItem("back", text["drafts.previous"]) { score.stepTechnique(-1) }
        Text(current.map { DraftTechniquesModel.title($0, text) } ?? text.count("drafts.techniqueCount", model.total))
            .dsType(.label)
            .foregroundStyle(Color.ds("plum"))
            .lineLimit(1)
        stepItem("fwd", text["drafts.next"]) { score.stepTechnique(1) }
        ItemDivider()
        ForEach([false, true], id: \.self) { variant in
            let key = variant ? (current.flatMap { score.recordingHeard($0) } != nil ? "drafts.pillRecording" : "drafts.pillVariant") : "drafts.pillNotes"
            word("play", text[key], compact: compact) {
                if let current { score.hearTechnique(current, variant: variant, pausing: player) }
            }
            .disabled(!(current.map { score.canHear($0, variant: variant) } ?? false))
        }
    }

    /// An item: its icon and words, or its icon alone where the pill does not fit (`compact`), its words for VoiceOver.
    private func word(_ icon: String, _ words: String, compact: Bool = false, on: Bool = false, hint: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) { itemLabel(icon, words, compact: compact) }
            .buttonStyle(DSItemStyle(on: on))
            .accessibilityLabel(words)
            .accessibilityHint(hint ?? "")
            .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func itemLabel(_ icon: String, _ words: String, compact: Bool) -> some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            Icon(name: icon, size: CGFloat.ds("icon-s"))
            if !compact { Text(words).dsType(.label).lineLimit(1) }
        }
    }
}

/// The draft's one first hint (v1.14 plan item 5): «Коснитесь ①, чтобы изменить место», under the draft's row as Für
/// Elise's stand under the bar (`FirstHintStrip`, never over the notes), on any draft's view until it goes for good on this
/// iPad: by its ✕, or once a place's card opens at its label (`DraftSeamsModel.label`), shown or not.
private struct DraftPlaceHint: View {
    @ObservedObject var seams: DraftSeamsModel
    let text: UIText

    var body: some View {
        FirstHintStrip(hints: .shared, order: [.place], playing: false, selected: false, insightsOpen: false, placeOpened: seams.label != nil, text: text)
    }
}

/// The toast of the step just taken on a draft's view, with its Undo (`drafts.undo`), which opens the view again; it is the
/// owner's Sources toast, so it stays as the view opens again. The toast of a draft just made from the piece (v1.10,
/// «Сохранить для гитары», «Сохранить в этой тональности») stands here too: its «Отменить» takes the draft away and the view closes (`close`).
struct DraftStepToast: View {
    @ObservedObject var owner: SourcesController
    let score: ScoreController
    let text: UIText
    let reopen: ((Landing) async -> Void)?
    let close: () -> Void

    var body: some View {
        if let toast = owner.toast, case .draftStep = toast.undo {
            SourcesToastView(sources: owner, toast: toast, text: text) {
                // Where the player is in the draft now, no step sent until it has opened (`reopening`).
                await owner.reopening { await reopen?(.tick(await score.tickInView() ?? 0)) }
            }
            .transition(.opacity)
        } else if let toast = owner.toast, case .draftMade = toast.undo {
            SourcesToastView(sources: owner, toast: toast, text: text) { close() }
                .transition(.opacity)
        }
    }
}

/// A draft's view on its screen over the piece (v1.1): after each step it opens again in its place (`reopen`, the
/// `ScoreScreen`'s), at the place asked, as music-core rebuilt it, its map and the assistant as they were; each number it
/// was open under is closed once the next shows or the screen goes, also one that opens after it has gone
/// (`DraftVisitPieces`, r-1).
struct ShownDraftScreen: View {
    @State private var piece: OpenPiece
    @State private var visit: DraftVisitPieces
    /// The draft's map, open or not, as the view opens again after each step.
    @State private var map: DraftMapOpen?
    /// The assistant of the draft's visit (v1.4): each screen the view opens again on is handed it, so a conversation in a
    /// place, and a question on its way, outlast the step that opened the view again; it goes with this screen.
    @StateObject private var assistant = AssistantController()
    let owner: SourcesController
    let viewing: String
    /// Opened by «С ассистентом · Pro» on the card «Новый черновик» (v1.5 d-11): the map open, the assistant on ①, once,
    /// as the screen first shows.
    @State private var assisting: Bool

    init(piece: OpenPiece, owner: SourcesController, viewing: String, assisting: Bool = false) {
        _piece = State(initialValue: piece)
        _visit = State(initialValue: DraftVisitPieces(showing: piece.id, close: ScoreScreenContent.ShownView.close))
        _map = State(initialValue: assisting ? .places : nil)
        self.owner = owner
        self.viewing = viewing
        _assisting = State(initialValue: assisting)
    }

    var body: some View {
        ScoreScreen(piece: piece, viewing: viewing, reopen: reopen, assistant: assistant)
            .environment(\.draftMap, $map)
            .id(piece.id)
            // Outside the view's identity, so only the whole screen going leaves the visit, not the view opened again.
            .background { Color.clear.onDisappear { visit.leave() } }
            .onAppear {
                guard assisting else { return }
                assisting = false
                Self.assist(assistant, on: piece.draft)
            }
    }

    /// The assistant opened on the first place of `draft` where it is offered there (a variant besides its base), in the
    /// role the map's «С ассистентом · Pro» opens it in (v1.5 d-11); it stays as the visit's first piece is read
    /// (`AssistantController.load`).
    static func assist(_ assistant: AssistantController, on draft: DraftViewAnswer.Draft?) {
        guard let draft, let first = draft.places.first, DraftAssistantSection.offered(first) else { return }
        DraftAssistantSection.open(assistant, on: first, of: draft)
    }

    /// The draft opened again by `drafts.open`, at `landing`'s tick, else at its start; as it was when it cannot be, and
    /// nothing once the screen has gone meanwhile (`visit` closes it).
    private func reopen(_ landing: Landing) async {
        guard let id = piece.draft?.id, let draft = owner.layers.draft(id), let next = await owner.openDraft(draft, at: landing.tick),
              let shown = visit.shown(next)
        else { return }
        piece = shown
    }
}
