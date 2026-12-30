import SwiftUI

/// A dialog of «Полка», on every screen (kit rules, «Области»: in the middle, corners `radius.2xl`, `scrim` under it, the `dialog`
/// shadow; canvas B-61, B-119, B-139): a card in the `window` tone with its title in `title-panel` and its close or its text button at the
/// header's end over a `hair` rule, its content inside the kit's 20, and its footer, on `PolkaDialogCard`.
struct PolkaDialog<Trailing: View, Content: View, Footer: View>: View {
    let title: String
    let width: CGFloat
    let close: () -> Void
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    /// The content's own height as last laid out; nil before that.
    @State private var insideHeight: CGFloat?

    var body: some View {
        PolkaDialogCard(width: width, close: close) {
            VStack(spacing: 0) {
                HStack(spacing: PolkaSpace.md) {
                    Text(title).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, PolkaSpace.sm)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    trailing
                }
                .padding(.leading, PolkaSpace.xl)
                .padding(.trailing, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.panelHeader)
                .polkaCatches()
                .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.hair) }
                // As high as its content, scrolling only when the room is lower than that: the screen, or what the
                // keyboard leaves of it. The same view either way, so a field typed in keeps the keyboard as the
                // keyboard takes the room (two views to choose from made the field anew, and it lost the keyboard).
                ScrollView {
                    inside.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { insideHeight = $0 }
                }
                .frame(maxHeight: insideHeight)
                .scrollBounceBehavior(.basedOnSize)
                footer
            }
        }
    }

    private var inside: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaSpace.xl)
    }
}

/// The card a dialog and the settings' sheet (B-97) stand on, whose controls are in the tones of a window: `window` with
/// corners `radius.2xl` and the `dialog` shadow, in the middle over the `scrim`. In portrait it narrows to the screen's width with the kit's margins (plan, «Книжная
/// ориентация»). A touch on the scrim closes it, as the canvas's dimmed library under it suggests; VoiceOver reads it as
/// modal and its escape closes it; it comes to the title as the window opens, and back to the button that opened it as it closes.
struct PolkaDialogCard<Content: View>: View {
    let width: CGFloat
    let close: () -> Void
    @ViewBuilder let content: Content
    /// What VoiceOver stood on as the window opened.
    @State private var opener: Any?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xxl)
        ZStack {
            PolkaColor.scrim
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
            content
                .frame(maxWidth: width)
                .polkaWindowTones()
                .background(PolkaColor.window, in: shape)
                .clipShape(shape)
                .polkaShadow(PolkaShadow.dialog)
                .padding(PolkaSpace.xl)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, close)
        }
        .onAppear {
            guard UIAccessibility.isVoiceOverRunning else { return }
            opener = UIAccessibility.focusedElement(using: .notificationVoiceOver)
            // The first element of what is modal now, which is the title.
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
        .onDisappear {
            if let opener { UIAccessibility.post(notification: .layoutChanged, argument: opener) }
        }
    }
}

extension View {
    /// Says a dialog's own message as the dialog opens, over the title VoiceOver comes to (`PolkaDialogCard`).
    func polkaSaysOnOpening(_ line: String) -> some View {
        onAppear {
            var words = AttributedString(line)
            words.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(words).post()
        }
    }
}

/// «Сохранено» where a dialog's saving button was: that button leaves the dialog open, and is back once something is changed.
struct PolkaDialogSaved: View {
    let text: UIText

    var body: some View {
        Text(text["polkaLibrary.saved"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
            .onAppear { UIAccessibility.post(notification: .announcement, argument: text["polkaLibrary.saved"]) }
    }
}

/// A dialog's foot, which does not scroll (instruction of 29 December, part 4, «Низ окна»; canvas B-119): at the start one line,
/// what is sent and what is in Pro (`note`), or a field apart from the buttons (`lead`, B-152: «Куда»), at the end the buttons,
/// «Отмена» first, the main one last. The line wraps and the buttons do not: short of room they stand under it, and at the last
/// one under another.
struct PolkaDialogButtons<Lead: View, Buttons: View>: View {
    private let lead: Lead?
    /// How the lead stands beside the buttons: a field on their line, its name over it.
    private let alignment: VerticalAlignment
    private let buttons: Buttons
    @ScaledMetric(relativeTo: .body) private var leadLeast = PolkaFormMeasure.noteLeast

    init(@ViewBuilder lead: () -> Lead, @ViewBuilder buttons: () -> Buttons) {
        self.lead = lead()
        alignment = .bottom
        self.buttons = buttons()
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: alignment, spacing: PolkaSpace.md) {
                lead?.frame(minWidth: leadLeast, idealWidth: leadLeast, maxWidth: .infinity, alignment: .leading)
                if lead == nil { Spacer(minLength: 0) }
                buttons
            }
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                lead
                HStack(spacing: PolkaSpace.md) {
                    Spacer(minLength: 0)
                    buttons
                }
            }
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                lead
                VStack(alignment: .trailing, spacing: PolkaSpace.sm) { buttons }
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.horizontal, PolkaSpace.xl)
        .padding(.vertical, PolkaSpace.lg)
        .polkaCatches()
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair) }
    }
}

/// The line at the start of a dialog's foot.
struct PolkaDialogNote: View {
    let line: String

    var body: some View {
        Text(line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
    }
}

extension PolkaDialogButtons where Lead == PolkaDialogNote {
    init(note: String? = nil, @ViewBuilder buttons: () -> Buttons) {
        lead = note.map { PolkaDialogNote(line: $0) }
        alignment = .center
        self.buttons = buttons()
    }
}

/// A name asked for (a new playlist, a selection saved, a recording's segment or mark): one field, then «Отмена» and
/// the action, which acts only on a name (the kit: an action that would do nothing is not offered, so it waits for
/// one), unless the name `mayBeEmpty` (a segment is saved with none, and an emptied name is taken off): then `save`
/// gets "" for none. `initial` is the name the field opens with, once: what is typed stays when the dialog is drawn or
/// shown again.
struct PolkaNameDialog: View {
    let title: String
    /// The field's name.
    let field: String
    /// What stands for the name while the field is empty: a material's own file name (E-materials-1).
    let unnamed: String?
    let action: String
    let text: UIText
    let line: String?
    let mayBeEmpty: Bool
    let save: (String) -> Void
    let close: () -> Void
    @State private var opensEmpty: Bool
    @State private var name: String
    @FocusState private var focused: Bool

    init(title: String, field: String, unnamed: String? = nil, action: String, text: UIText, line: String? = nil, initial: String = "",
         mayBeEmpty: Bool = false, save: @escaping (String) -> Void, close: @escaping () -> Void) {
        self.title = title
        self.field = field
        self.unnamed = unnamed
        self.action = action
        self.text = text
        self.line = line
        self.mayBeEmpty = mayBeEmpty
        self.save = save
        self.close = close
        _opensEmpty = State(initialValue: initial.isEmpty)
        _name = State(initialValue: initial)
    }

    var body: some View {
        PolkaDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let line {
                    Text(line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PolkaLabelledField(label: field, focused: focused, opensEmpty: opensEmpty) {
                    TextField("", text: $name, prompt: unnamed.map { Text($0) })
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(done)
                        .accessibilityLabel(field)
                        .padding(.trailing, PolkaFormMeasure.inset)
                }
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(action, action: done).buttonStyle(.polka(.main))
                    .disabled(!mayBeEmpty && LibraryShelf.clean(name) == nil)
            }
        }
        .onAppear { focused = true }
    }

    private func done() {
        let clean = LibraryShelf.clean(name)
        guard mayBeEmpty || clean != nil else { return }
        close()
        save(clean ?? "")
    }
}
