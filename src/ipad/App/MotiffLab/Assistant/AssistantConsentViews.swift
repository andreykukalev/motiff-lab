import SwiftUI

/// What the consent's card (canvas B-24d) and the page «ИИ» (B-98, B-160) show alike: music-core's list in the
/// musician's words. Here only its look; what is on it, and what of it is new, is `AssistantConsentList`'s.

/// What is asked about: «Новое» when something was added since the list agreed to, else the whole list under `heading`
/// (none in the card, whose title says it).
struct AssistantConsentAsked: View {
    let list: AssistantConsentList
    var heading: String?
    let text: UIText

    var body: some View {
        if list.added.isEmpty {
            AssistantConsentLines(heading: heading, lines: list.items.map { text[$0.key] })
        } else {
            AssistantConsentLines(heading: text["padAssistant.consent.new"], lines: list.added.map { text[$0.key] })
        }
    }
}

/// «Как и раньше»: the rest in one line, only beside «Новое».
struct AssistantConsentAsBefore: View {
    let list: AssistantConsentList
    let text: UIText

    var body: some View {
        if !list.added.isEmpty && list.added.count < list.items.count {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                AssistantConsentHeading(title: text["padAssistant.consent.asBefore"])
                AssistantConsentWords(words: list.asBefore(text))
            }
        }
    }
}

/// «Не получает никогда» of the page: files, sound and drawings, and that other features send files of their own.
struct AssistantConsentNever: View {
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            AssistantConsentLines(heading: text["padAssistant.consent.never"],
                                  lines: ["files", "sound", "ink"].map { text["padAssistant.consent.never.\($0)"] })
            AssistantConsentNote(words: text["padAssistant.consent.elsewhere"])
        }
    }
}

/// Under a list or a button, muted: where it goes, what waits.
struct AssistantConsentNote: View {
    let words: String

    var body: some View {
        Text(words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The card the first question shows, and a question after the list changed (canvas B-24d; brief 4.14.6): in the panel's
/// scrolling content, with `AssistantConsentButtons` as the panel's footer, which stays in sight.
struct AssistantConsentCard: View {
    let list: AssistantConsentList
    let text: UIText

    var body: some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                Text(text[list.title]).polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                AssistantConsentAsked(list: list, text: text)
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    AssistantConsentHeading(title: text["padAssistant.consent.never"])
                    AssistantConsentWords(words: text["padAssistant.consent.never.line"])
                }
                AssistantConsentNote(words: list.goes(text))
                AssistantConsentAsBefore(list: list, text: text)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-assistant-consent")
    }
}

/// «Согласиться» and «Не сейчас», one size, and that the question waits (canvas B-24d); one under the other where large
/// text leaves no room for both.
struct AssistantConsentButtons: View {
    let text: UIText
    let agree: () -> Void
    let notNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) { buttons }
                VStack(spacing: PolkaSpace.sm) { buttons }
            }
            AssistantConsentNote(words: text["padAssistant.consent.waits"])
        }
    }

    @ViewBuilder private var buttons: some View {
        button("padAssistant.consent.agree", .check, action: agree).buttonStyle(.polka(.main))
        button("padAssistant.consent.notNow", .x, action: notNow).buttonStyle(.polka(.normal))
    }

    private func button(_ title: String, _ icon: PolkaIconName, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(text[title]).lineLimit(1) } icon: { PolkaIcon(icon, size: PolkaMeasure.iconMedium) }
                .frame(maxWidth: .infinity)
        }
    }
}

private struct AssistantConsentHeading: View {
    let title: String

    var body: some View {
        Text(title).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct AssistantConsentWords: View {
    let words: String

    var body: some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
    }
}

/// Lines with a dot each, the words of a long one under each other.
private struct AssistantConsentLines: View {
    let heading: String?
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            if let heading { AssistantConsentHeading(title: heading) }
            ForEach(lines, id: \.self) { line in
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                    AssistantConsentWords(words: "•").accessibilityHidden(true)
                    AssistantConsentWords(words: line)
                }
            }
        }
    }
}
