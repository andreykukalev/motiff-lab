import SwiftUI

/// «Мои наблюдения» in the list's place (brief 4.14.9; canvas B-155): the musician's own observations about music,
/// common to all pieces, on one paper card, the latest first, each with its day; «Записать» by text or by voice. With
/// none, what is missing is said in the kit's one line with the same two buttons under it (rule 19). The app adds no
/// words, count or grade of its own. A file that cannot be read, or that a later build saved, is said in one line and
/// offers nothing to change (E-observations-2).
struct PolkaLibraryObservations: View {
    /// The section's title stands here (landscape); in portrait the screen's bar holds it.
    let titled: Bool
    let text: UIText
    @EnvironmentObject private var model: PolkaLibraryObservationsModel

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            header
            switch model.shown {
            case .loading:
                Spacer(minLength: 0)
            case .unreadable:
                caption("polkaLibrary.observations.unreadable")
                Spacer(minLength: 0)
            case .list(let observations, let readOnly):
                if readOnly { caption("polkaLibrary.observations.later") }
                if observations.isEmpty {
                    none(readOnly: readOnly)
                } else {
                    if !readOnly { caption("polkaLibrary.observations.line") }
                    list(observations, readOnly: readOnly)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task { await model.load() }
        .accessibilityIdentifier("ml-library-observations")
    }

    /// The title and, over a list that can change, the two ways to write.
    @ViewBuilder private var header: some View {
        if titled || writes {
            HStack(spacing: PolkaSpace.md) {
                if titled {
                    Text(text["polkaLibrary.observations"]).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink).lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                if writes { ways }
            }
            .frame(minHeight: PolkaSize.control)
        }
    }

    /// Whether the buttons stand over the list; with nothing written they stand under the line that says so.
    private var writes: Bool {
        if case .list(let observations, readOnly: false) = model.shown { return !observations.isEmpty }
        return false
    }

    private var ways: some View {
        HStack(spacing: PolkaSpace.sm) {
            Button { model.writing = .new(byVoice: true) } label: {
                PolkaIcon(.mic).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(text["polkaLibrary.observations.voice"])
            .help(text["polkaLibrary.observations.voice"])
            .accessibilityIdentifier("ml-observations-voice")
            Button { model.writing = .new(byVoice: false) } label: {
                Label { Text(text["polkaLibrary.observations.write"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
            }
            .buttonStyle(.polka(.main))
            .accessibilityLabel(text["polkaLibrary.observations.write.spoken"])
            .accessibilityIdentifier("ml-observations-write")
        }
    }

    private func none(readOnly: Bool) -> some View { // E-observations-1
        VStack(spacing: PolkaSpace.sm) {
            PolkaMissingLine(words: text["polkaLibrary.observations.none"], alignment: .center)
            if !readOnly { ways }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, PolkaSpace.xxxl)
    }

    private func list(_ observations: [OwnObservation], readOnly: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(observations) { observation in
                    if observation.id != observations.first?.id { PolkaRule() }
                    PolkaLibraryObservationRow(observation: observation, actions: readOnly ? [] : actions(observation), text: text)
                }
            }
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
            .padding(.bottom, PolkaSpace.lg)
        }
    }

    private func actions(_ observation: OwnObservation) -> [PolkaAction] {
        [PolkaAction(title: text["polkaLibrary.observations.edit"]) { model.writing = .edit(observation) },
         PolkaAction(title: text["polkaLibrary.observations.delete"]) { Task { await model.delete(observation) } }]
    }

    private func caption(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The day an observation was written, «22 декабря», with its year once that is not this one; nil for a date that
    /// does not read (E-observations-7).
    static func day(_ at: String, language: String, now: Date = Date(), zone: TimeZone = .current) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        guard let date = VersionEntry.date(at) else { return nil }
        let template = calendar.isDate(date, equalTo: now, toGranularity: .year) ? "dMMMM" : "dMMMMy"
        return PolkaLabelWords.day(at, language: language, zone: zone, template: template)
    }
}

/// An observation of the list: its words, its day under them, and «⋯» at its end. The whole row opens what «⋯» holds,
/// «Изменить» and «Удалить», which VoiceOver has as the row's actions too; with no `actions` it is only read.
private struct PolkaLibraryObservationRow: View {
    let observation: OwnObservation
    let actions: [PolkaAction]
    let text: UIText
    @State private var open = false

    var body: some View {
        if actions.isEmpty {
            words.accessibilityElement(children: .combine)
        } else {
            Button {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                open = true
            } label: { words }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
            .accessibilityHint(text["polkaLibrary.observations.more"])
            .accessibilityActions {
                ForEach(Array(actions.enumerated()), id: \.offset) { _, action in
                    Button(action.title, action: action.perform)
                }
            }
            // The popover's tip is at «⋯», though the whole row opens it.
            .overlay(alignment: .topTrailing) {
                Color.clear
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .polkaPopover(isPresented: $open) { PolkaLibraryMoreItems(actions: actions) { open = false } }
                    .allowsHitTesting(false)
            }
        }
    }

    private var words: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(observation.text).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                if let day = PolkaLibraryObservations.day(observation.createdAt, language: text.language) {
                    Text(day).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, PolkaSpace.md)
            Spacer(minLength: PolkaSpace.sm)
            if !actions.isEmpty {
                PolkaIcon(.more, size: PolkaMeasure.iconLarge)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, PolkaSpace.lg)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
    }
}

/// What «Мои наблюдения» lays over the library's screen: the dialog an observation is written in, under which the
/// screen is out of VoiceOver's reach, and the notice with «Вернуть». It owns the section's model.
struct PolkaLibraryObservationsHost: ViewModifier {
    let text: UIText
    @StateObject private var model: PolkaLibraryObservationsModel

    init(text: UIText) {
        self.text = text
        _model = StateObject(wrappedValue: PolkaLibraryObservationsModel(text: text))
    }

    func body(content: Content) -> some View {
        content
            .environmentObject(model)
            .accessibilityHidden(model.writing != nil)
            .overlay(alignment: .bottom) { PolkaLibraryObservationsNotice(model: model, told: model.told, text: text) }
            .overlay {
                if let writing = model.writing {
                    PolkaLibraryObservationDialog(writing: writing, unsaved: model.unsaved, text: text, keep: model.keep, save: model.save,
                                                  close: model.close)
                }
            }
    }
}

private struct PolkaLibraryObservationsNotice: View {
    let model: PolkaLibraryObservationsModel
    @ObservedObject var told: PolkaTold
    let text: UIText

    var body: some View {
        if let notice = told.notice {
            PolkaNotice(text: notice.text, action: model.bringsBack(notice.id)
                ? PolkaAction(title: text["polkaPiece.bringBack"]) { Task { await model.bringBack() } } : nil)
                .padding(PolkaSpace.lg)
                .frame(maxWidth: PolkaMeasure.dialogWidth)
                .id(notice.id)
        }
    }
}
