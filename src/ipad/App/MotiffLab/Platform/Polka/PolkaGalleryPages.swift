#if DEBUG
import SwiftUI

// The gallery's pages of cards, panels, floating things and the kit's values (PolkaGallery.swift).

struct PolkaGalleryCards: View {
    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Карточка: обычная, выбранная") {
                VStack(spacing: PolkaSpace.md) {
                    PolkaCard { Text("Сейчас круг 3: 75 %, цель 100 %.").polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink) }
                    PolkaCard(selected: true) { Text("Темп пьесы: ♩ = 72 · из нот").polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink) }
                }
            }
            PolkaGallerySample(name: "Карточка ответа: определено, предположение, не хватает данных") {
                PolkaGalleryAnswers()
            }
        }
    }
}

/// The three answers, as the canvas's B-03 has two of them.
struct PolkaGalleryAnswers: View {
    var body: some View {
        VStack(spacing: PolkaSpace.md) {
            PolkaAnswerCard(.determined, title: "Тональность", lead: "Ля минор. Дом здесь нота ля.") {
                PolkaGalleryAnswerAction(words: "Послушать гамму")
            }
            PolkaAnswerCard(.assumed, title: "Куда идёт гармония",
                            lead: "Похоже, она дважды уходит от дома и возвращается: Am → E → Am.",
                            basis: "Последний аккорд, в такте 8, остался без имени: там звучат только ля и ми.") {
                PolkaGalleryAnswerAction(words: "Сыграть этот ход")
            }
            PolkaAnswerCard(.missing, title: "Аккорд в такте 8", lead: "Звуков мало: аккорд остаётся без имени.") {
                EmptyView()
            }
        }
    }
}

struct PolkaGalleryAnswerAction: View {
    let words: String

    var body: some View {
        VStack(spacing: 0) {
            PolkaRule()
            Button(words) {}
                .buttonStyle(.polka(.text, place: .panel))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, PolkaSpace.sm)
        }
    }
}

struct PolkaGalleryPanels: View {
    /// The panel's height on the canvas: the screen less the top bar, the strip and the shelf (B-03, B-65).
    private let height = PolkaSize.screenLandscape.height - PolkaSize.topbar - PolkaSize.stripRest - PolkaSize.shelf
    private let place = PolkaPanelPlace(name: "Тема", handwritten: true, bars: "такты 1–8")

    var body: some View {
        PolkaFlow {
            PolkaGallerySample(name: "Панель справа") {
                PolkaPanel(name: "Гармония и строение", row: PolkaPanelPlaceRow(place: place)) {
                    PolkaPanelHeader(title: "Гармония и строение", icon: .chord, close: polkaGalleryAction("Закрыть панель"))
                } content: {
                    PolkaGalleryAnswers()
                } footer: {
                    Button("Попробовать в нотах") {}
                        .buttonStyle(.polka(.main, place: .panel))
                        .padding(PolkaSpace.lg)
                }
                .frame(width: PolkaSize.panelWidth, height: height)
            }
            PolkaGallerySample(name: "Панель окном, половина экрана") {
                PolkaPanel(name: "Звук записи", row: PolkaPanelPlaceRow(place: place), narrow: true, edged: false) {
                    PolkaPanelWindowBar(title: "Звук записи", close: polkaGalleryAction("Закрыть панель"))
                } content: {
                    PolkaCard { Text("Послушали, сыграли сами, отрезок звучит снова.").polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink) }
                } footer: {
                    Button("Вернуть как в записи") {}
                        .buttonStyle(.polka(.normal, place: .panel))
                        .padding(PolkaSpace.lg)
                }
                .frame(width: PolkaSize.screenLandscape.width / 2, height: height / 2)
            }
            PolkaGallerySample(name: "Шапка карточки, то же с названием в полтора раза длиннее") {
                VStack(spacing: PolkaSpace.md) {
                    cardHeader("Ассистент")
                    cardHeader("Ассистент по музыке")
                }
                .frame(width: PolkaSize.panelWidth)
            }
        }
    }

    private func cardHeader(_ title: String) -> some View {
        let more = PolkaPanelCard.More(title: "Все разговоры", icon: .list, id: "gallery-more") {}
        return PolkaPanelHeader(title: title, icon: .ask, card: PolkaPanelCard(more: more), close: polkaGalleryAction("Закрыть панель"))
    }
}

struct PolkaGalleryFloating: View {
    @State private var open = false
    @State private var turning = "scroll"

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Всплывающее окно: коснитесь, чтобы открыть") {
                Button { open = true } label: { PolkaIcon(.more, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin) }
                    .buttonStyle(PolkaPressStyle())
                    .accessibilityLabel("Ещё: о пьесе, источники нот, настройки")
                    .polkaPopover(isPresented: $open) {
                        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                            Text("Как читать").polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                            PolkaSegments(name: "Листать", options: [
                                PolkaOption(value: "pages", title: "Страницами"), PolkaOption(value: "scroll", title: "Лентой"),
                            ], selection: $turning)
                            .fixedSize()
                        }
                    }
            }
            PolkaGallerySample(name: "Сообщение: с действием и без него") {
                VStack(spacing: PolkaSpace.md) {
                    PolkaNotice(text: "Место теперь 5–9", action: polkaGalleryAction("Вернуть 5–8"))
                    PolkaNotice(text: "Звук загружается")
                    PolkaNotice(text: "Своих фраз нет")
                }
            }
        }
    }
}

struct PolkaGalleryType: View {
    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Стили текста") {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    ForEach(PolkaType.all, id: \.name) { entry in
                        Text("\(entry.name) · Тема ♩ ♯ ♭").polkaText(entry.style).foregroundStyle(PolkaColor.ink)
                    }
                }
            }
            PolkaGallerySample(name: "Цвета темы") {
                PolkaFlow(spacing: PolkaSpace.sm) {
                    ForEach(PolkaPalette.byName.keys.sorted(), id: \.self) { name in
                        PolkaGallerySwatch(name: name, pair: PolkaPalette.byName[name] ?? PolkaPalette.ink)
                    }
                }
            }
            PolkaGallerySample(name: "Значки") {
                PolkaFlow(spacing: PolkaSpace.sm) {
                    ForEach(PolkaIconName.allCases, id: \.self) { icon in
                        VStack(spacing: PolkaSpace.xs) {
                            PolkaIcon(icon, size: PolkaMeasure.iconShelf)
                            Text(icon.rawValue).polkaText(PolkaType.small)
                        }
                        .foregroundStyle(PolkaColor.ink)
                        .frame(minWidth: PolkaSize.reach)
                    }
                }
            }
        }
    }
}

struct PolkaGallerySwatch: View {
    let name: String
    let pair: PolkaColorPair

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            RoundedRectangle(cornerRadius: PolkaRadius.xs)
                .fill(Color(polka: pair))
                .overlay { RoundedRectangle(cornerRadius: PolkaRadius.xs).strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaSize.lineWidth) }
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            Text(name).polkaText(PolkaType.small).foregroundStyle(PolkaColor.ink)
        }
        .frame(minWidth: PolkaSize.reach, alignment: .leading)
    }
}
#endif
