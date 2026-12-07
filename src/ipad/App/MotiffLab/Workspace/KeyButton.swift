import SwiftUI

// «Тональность» on the bottom shelf (v1.13 plan item 1, the lead's decision 1: the key its own button beside the tempo,
// «Инструмент» only the instrument): the button, its item in the shelf's «⋯» and the popover both open (`KeyMenuRow`).
// What the key is and what it says are `KeyViewModel`'s; where the shelf puts it is `Pill`'s.

/// The key on the shelf: «Тональность: ля минор», moved «ля минор → си минор» in plum, as what the app made (the Tag
/// «+3» «Инструмент» carried until v1.13); a tap opens «Тональность» over it. It shows `model` and calls `choose` and `save`.
struct KeyButton: View {
    @ObservedObject var model: KeyViewModel
    let text: UIText
    /// The player's key, in semitones from the written notes (`ScoreController.chooseKey`; on the PDF, kept for the Notes,
    /// which open).
    let choose: (Int) -> Void
    /// «Сохранить в этой тональности» (`ScoreScreenContent.saveInKey`); nil where it is not offered (the PDF).
    let save: (() -> Void)?
    /// Where the shelf is short of room (E-key-18): the key shown alone, the icon saying it is the key.
    var short = false
    @State private var open = false

    var body: some View {
        let form: KeyWords = short ? .short : .shelf
        Button {
            open.toggle()
        } label: {
            HStack(spacing: CGFloat.ds("s-2")) {
                Icon(name: "keysig", size: CGFloat.ds("icon-s"))
                // The widest words this piece's keys can say hold the width (E-key-18), as the place's and the tempo's do: a key
                // chosen in the popover never changes the shelf's size, so the shelf keeps its layout and the popover stays.
                ZStack(alignment: .leading) {
                    ForEach(model.widest(text, form), id: \.self) { Text($0).hidden() }
                    Text(model.words(text, form))
                }
                .lineLimit(1)
            }
        }
        .buttonStyle(DSItemStyle(on: open, moved: model.moved))
        .accessibilityLabel(model.spoken(text))
        .accessibilityHint(text["key.buttonHint"])
        .accessibilityIdentifier("ml-shelf-key")
        // At the accessibility text sizes the shelf's type stops growing (`Pill`, E-shelf-6): a long press shows it whole.
        .accessibilityShowsLargeContentViewer {
            Label(model.words(text, .menu), image: "ic-keysig")
        }
        .keyPopover(isPresented: $open, key: self)
    }

    /// The same key, `short` or not, for the layout the shelf tries.
    func shortened(_ short: Bool) -> KeyButton {
        var key = self
        key.short = short
        return key
    }
}

/// The key as an item of the shelf's «⋯» while the shelf has no room for it (E-key-18, as the tempo's `TempoMenuItem`): its
/// words whole; a press opens «Тональность» at «⋯».
struct KeyMenuItem: View {
    @ObservedObject var model: KeyViewModel
    let text: UIText
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Label(model.words(text, .menu), image: "ic-keysig")
        }
    }
}

extension View {
    /// «Тональность» in a popover under this view: the shelf's key, or its «⋯» while the key is in it. «Сохранить в этой
    /// тональности» closes it first, as the draft it makes opens in the piece's place.
    func keyPopover(isPresented: Binding<Bool>, key: KeyButton) -> some View {
        stripPopover(isPresented: isPresented) {
            BarMenuScroll {
                KeyMenuRow(model: key.model, text: key.text, choose: key.choose, save: key.save.map { save -> () -> Void in
                    {
                        isPresented.wrappedValue = false
                        save()
                    }
                })
                .padding(CGFloat.ds("s-4"))
            }
        }
    }
}
