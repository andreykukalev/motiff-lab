import SwiftUI

/// A place's card (v1.1 on the draft's map; v1.4, F3, also the ▾ menu at the place's label on the page, the drafts spec
/// «Экран (iPad)»: «① Ноты 9–16 + Запись · 2 варианта ▾»). Since v1.14 (plan items 2 to 4) it starts with «Изменить»: the
/// key and the tempo (`DraftPlaceChanges`), the place's length and «Найти на записи» (v1.4, `DraftLengthRow`,
/// `DraftRecordingRow`) and, at the label, «С ассистентом · Pro» (the map has its own section under the card); then «▶ Как
/// было» and «▶ Как стало» (`DraftPlaceHearing`); then, with a second variant only (`DraftOnRequest`), its variants, the
/// base marked «основа», any other made the base («Сделать основой», asked first, as the place's steps go) or moved to
/// another place, a new place at the end or the shelf («Перенести…», asked first when steps take from it), and «Взять всё
/// уверенное · N». Each step is music-core's (`drafts.transpose`, `drafts.tempo`, `drafts.base`, `drafts.place`,
/// `drafts.addFromRecording`, `drafts.resize`, `drafts.takeSure`), undone from its toast; once taken, the card at the
/// label goes (`taken`) and the draft's view opens again where the player is, the map as it was.
struct DraftPlaceContent: View {
    @ObservedObject var score: ScoreController
    @ObservedObject var techniques: DraftTechniquesModel
    let place: DraftViewAnswer.Place
    let draft: DraftViewAnswer.Draft
    @ObservedObject var owner: SourcesController
    let text: UIText
    /// The card at the place's label (v1.14), which offers «С ассистентом · Pro» itself; on the map its own section does.
    var atLabel = false
    let reopen: ((Landing) async -> Void)?
    /// What else a step taken does here: the card at the label goes; nothing on the map.
    var taken: @MainActor () -> Void = {}
    @Environment(\.draftMap) private var map
    @EnvironmentObject private var assistant: AssistantController
    @State private var asked: Asked?
    /// Why the last step was not taken: in the card's own words, or music-core's for a change of the draft's structure.
    @State private var refusal: String?
    /// The place «Найти на записи» searches for (`DraftRecordingRow`), while it does: the card's other steps wait, so none
    /// is sent in place of the stretch it puts in.
    @State private var searching: DraftViewAnswer.Place?

    /// A step the card asks about first, as it drops what was taken from the variant (a new base, a variant moved out).
    private struct Asked {
        let title: String
        let line: String
        let button: String
        let step: @MainActor () async -> Bool
    }

    var body: some View {
        let sure = techniques.places.first { $0.place == place.id }?.sure ?? 0
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["drafts.change"]).overline()
            DraftPlaceChanges(score: score, place: place, draft: draft, owner: owner, text: text) { take($0) }
            DraftLengthRow(place: place, draft: draft, owner: owner, text: text) { take(told: true, $0) }
            DraftRecordingRow(place: place, draft: draft, owner: owner, text: text, asked: $searching) { take(told: true, $0) }
            // At the label, on a screen with the draft's map to open it on (`ShownDraftScreen`).
            if atLabel, map != nil, DraftAssistantSection.offered(place) {
                Button(action: assist) { DraftAssistantLabel(text: text) }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .accessibilityHint(text["drafts.withAssistantHint"])
            }
            DraftPlaceHearing(score: score, place: place, text: text)
            if DraftOnRequest.variantsShown(place) {
                ForEach(place.variants, id: \.id) { variant in
                    variantRow(variant)
                }
                Button(text.format("drafts.takeSureCount", String(sure))) { take { await owner.takeSure(place, of: draft.id) } }
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .disabled(sure == 0)
            }
            if let refusal {
                Text(refusal).dsType(.caption).foregroundStyle(Color.ds("danger")).fixedSize(horizontal: false, vertical: true)
            }
        }
        // A step on its way or the view opening again after it (`SourcesController.stepping`), or a search on the
        // recordings: the card's steps wait for it.
        .disabled(owner.stepping || searching != nil)
        .onChange(of: place) { _, _ in refusal = nil }
        .confirmationDialog(asked?.title ?? "", isPresented: Binding(get: { asked != nil }, set: { if !$0 { asked = nil } }), titleVisibility: .visible, presenting: asked) { asked in
            Button(asked.button, role: .destructive) { take(asked.step) }
            Button(text["common.cancel"], role: .cancel) {}
        } message: { asked in
            Text(asked.line)
        }
    }

    /// A variant of the place: its words, the base marked; any other «Сделать основой» and moved elsewhere.
    private func variantRow(_ variant: DraftViewAnswer.Variant) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(variant.label).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
                if variant.base { Tag(text: text["drafts.baseTag"], kind: .plain) }
            }
            if !variant.base {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Button(text["drafts.makeBase"]) { makeBase(variant) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    Menu {
                        ForEach(draft.places.filter { $0.id != place.id }, id: \.id) { other in
                            Button(text.format("drafts.toPlace", other.label)) { move(variant, into: other.id) }
                        }
                        Button(text["drafts.toNewPlace"]) { move(variant, into: nil) }
                        Button(text["drafts.moveToShelf"]) { move(variant, into: nil, shelf: true) }
                    } label: {
                        DraftMenuLabel(icon: "move", words: text["drafts.move"])
                    }
                }
            }
        }
    }

    /// «С ассистентом · Pro» at the label (v1.14, Andrei's answer 3 of 2026-12-07): the card goes and the draft's map opens
    /// with the assistant on this place, as the map's own button opens it there (DRAFT-11, E-draft14-11).
    private func assist() {
        taken()
        map?.wrappedValue = .places
        DraftAssistantSection.open(assistant, on: place, of: draft)
    }

    /// «Сделать основой»: asked first, as every step of the place (приёмы, transposition, tempo) and the anchors of all its
    /// variants go with the old base; how many steps, where there are any.
    private func makeBase(_ variant: DraftViewAnswer.Variant) {
        let steps = place.steps > 0 ? text.count("drafts.baseSteps", place.steps) + " " : ""
        asked = Asked(title: text.format("drafts.baseTitle", variant.label), line: steps + text["drafts.baseLine"], button: text["drafts.makeBase"]) {
            await owner.makeBase(variant, of: place, in: draft.id)
        }
    }

    /// A variant moved out of its place, asked first when steps take from it, as they go with it.
    private func move(_ variant: DraftViewAnswer.Variant, into other: String?, shelf: Bool = false) {
        let step: @MainActor () async -> Bool = { await owner.put(variant.id, label: variant.label, into: other, shelf: shelf, of: draft.id) }
        guard variant.steps > 0 else { return take(step) }
        asked = Asked(title: text.format("drafts.moveTitle", variant.label), line: text["drafts.moveLine"], button: text["drafts.moveButton"], step: step)
    }

    /// A step on the draft: taken, the view opens again where the player is; refused, the card says so, in music-core's
    /// words when `told` (a change of the draft's structure, v1.4). No other step goes until the view has opened again
    /// (`reopening`).
    private func take(told: Bool = false, _ step: @escaping @MainActor () async -> Bool) {
        Task {
            let done = await step()
            guard done else {
                refusal = owner.refusal(done, told: told, otherwise: text["drafts.refused"])
                return
            }
            refusal = nil
            taken()
            await owner.reopening { await reopen?(.tick(await score.tickInView() ?? 0)) }
        }
    }
}

/// A menu's label on a draft's cards and map: its icon and words in the second ink, a touch target high.
struct DraftMenuLabel: View {
    let icon: String
    let words: String

    var body: some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            Icon(name: icon, size: CGFloat.ds("icon-s"))
            Text(words).dsType(.label)
        }
        .foregroundStyle(Color.ds("ink-2"))
        .frame(minHeight: CGFloat.ds("h-touch"))
    }
}
