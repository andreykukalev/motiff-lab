#if DEBUG
import SwiftUI

// The gallery's page of a window's parts (PolkaGallery.swift): B-119's, then the same with names half as long again, where a
// longer language is tried (Andrei, 29 December: no German, lengthened words instead).

struct PolkaGalleryWindows: View {
    @State private var bars = "notes"
    @State private var metre = "3/8"
    @State private var tempo = ""
    @State private var refused = "20"
    @State private var title = "Вальс ля минор"
    @State private var mail = ""

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Окно: переключатель, поля, подложка") {
                window(track: ["По нотам пьесы", "По записи"], names: ["Размер", "Темп"], sources: ["из нот пьесы", Self.bounds + " уд/мин"], unknown: "Не знаю")
            }
            PolkaGallerySample(name: "То же с подписями в полтора раза длиннее") {
                window(track: ["По нотам пьесы целиком", "По самой записи"], names: ["Размер такта", "Темп пьесы"],
                       sources: ["из основных нот пьесы", Self.bounds + " ударов в минуту"], unknown: "Пока не знаю")
            }
            PolkaGallerySample(name: "Поле: с действием, пустое для письма, с ошибкой") {
                VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                    PolkaLabelledField(label: "Название", focused: false) {
                        Text("Вернуть из файла").polkaText(PolkaType.caption.medium).underline()
                    } field: {
                        TextField("", text: $title)
                    }
                    PolkaLabelledField(label: "Почта", focused: false, opensEmpty: true) { TextField("", text: $mail) }
                    PolkaNumberField(label: "Темп", source: Self.bounds + " уд/мин", typed: $refused, range: Self.tempos, unknown: "Не знаю",
                                     outside: "Темп " + Self.bounds)
                }
                .padding(PolkaSpace.xl)
                .polkaWindowTones()
                .background(PolkaColor.window)
            }
        }
    }

    /// Any range will do here, so it is of the kit's numbers, and the samples' words are said by it.
    private static let tempos = Int(PolkaSpace.xxxl)...Int(PolkaSize.speedPopover)
    private static let bounds = "\(tempos.lowerBound)–\(tempos.upperBound)"

    private func window(track: [String], names: [String], sources: [String], unknown: String) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.lg) {
            PolkaSegments(name: names[0], options: zip(["notes", "sound"], track).map { PolkaOption(value: $0, title: $1) }, selection: $bars)
            PolkaFieldColumns {
                PolkaListField(label: names[0], source: sources[0],
                               options: ["3/8", unknown].map { PolkaOption(value: $0, title: $0) }, selection: $metre)
                PolkaNumberField(label: names[1], source: sources[1], typed: $tempo, range: Self.tempos, unknown: unknown, outside: sources[1])
            }
            VStack(spacing: PolkaSpace.sm) {
                PolkaChoiceRow(title: track[0], chosen: bars == "notes") { bars = "notes" }
                PolkaChoiceRow(title: track[1], chosen: bars == "sound") { bars = "sound" }
            }
            Text("Где стоит «Не знаю», приложение предположит само.").polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2).polkaPlate()
        }
        .padding(PolkaSpace.xl)
        .polkaWindowTones()
        .background(PolkaColor.window)
    }
}
#endif
