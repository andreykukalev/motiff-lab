#if DEBUG
import SwiftUI

// The gallery's pages of controls: the buttons, the shelf's controls and the choices (PolkaGallery.swift).

struct PolkaGalleryButtons: View {
    private struct Kind: Identifiable {
        let kind: PolkaButtonStyle.Kind
        let name: String
        let words: String
        var id: String { name }
    }

    private let kinds = [
        Kind(kind: .main, name: "Главная кнопка", words: "Получить Pro"),
        Kind(kind: .normal, name: "Обычная кнопка", words: "Отправить на распознавание"),
        Kind(kind: .text, name: "Текстовая кнопка", words: "Убрать ответ"),
        Kind(kind: .danger, name: "Опасное действие", words: "Удалить пьесу…"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxl) {
            ForEach(kinds) { kind in
                PolkaFlow {
                    PolkaGallerySample(name: "\(kind.name): обычное") { Button(kind.words) {}.buttonStyle(.polka(kind.kind)) }
                    PolkaGallerySample(name: "нажатое") { PolkaButtonStyle.look(kind.kind, state: PolkaControlState(pressed: true)) { Text(kind.words) } }
                    PolkaGallerySample(name: "недоступное") { PolkaButtonStyle.look(kind.kind, state: PolkaControlState(enabled: false)) { Text(kind.words) } }
                    PolkaGallerySample(name: "фокус") { PolkaButtonStyle.look(kind.kind, state: PolkaControlState(focused: true)) { Text(kind.words) } }
                    PolkaGallerySample(name: "в панели") { Button(kind.words) {}.buttonStyle(.polka(kind.kind, place: .panel)) }
                }
            }
        }
    }
}

struct PolkaGalleryShelf: View {
    @State private var repeating = true
    @State private var panelOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Блок места: своя фраза с панелью, длинное своё имя, место по тактам, отрезок записи, запись без отрезка, ждёт звук") {
                PolkaFlow {
                    PolkaPlaceBlock(place: .phrase(name: "Тема", bars: "1–8"), spoken: "Выбрано: такты 1–8, своя фраза «Тема»",
                                    clear: polkaGalleryAction("Снять место"),
                                    panel: PolkaAction(title: "Открыть настройки места") { panelOpen.toggle() }, panelOpen: panelOpen,
                                    width: PolkaMeasure.shelfPlaceBlockWidth + PolkaMeasure.shelfIconButtonWidth)
                    PolkaPlaceBlock(place: .phrase(name: "светлая середина", bars: "9–16"), spoken: "Выбрано: такты 9–16, своя фраза «светлая середина»",
                                    clear: polkaGalleryAction("Снять место"), panel: polkaGalleryAction("Открыть настройки места"),
                                    width: PolkaMeasure.shelfPlaceBlockWidth + PolkaMeasure.shelfIconButtonWidth)
                    PolkaPlaceBlock(place: .bars(name: "10–13", bars: ""), spoken: "Выбрано: такты 10–13",
                                    clear: polkaGalleryAction("Снять место"), panel: polkaGalleryAction("Открыть настройки места"),
                                    width: PolkaMeasure.shelfPlaceBlockWidth + PolkaMeasure.shelfIconButtonWidth)
                    PolkaPlaceBlock(place: .bars(name: "13,4 с", bars: "0:12,4–0:25,8"), spoken: "Выбрано: отрезок записи с 0:12,4 по 0:25,8",
                                    clear: polkaGalleryAction("Снять место"), width: PolkaMeasure.shelfPlaceWidth)
                    PolkaPlaceBlock(place: .sound(name: "с 0:42", detail: "запись, 3:18"), spoken: "Звук с 0:42, запись, 3:18",
                                    clear: polkaGalleryAction("Снять место"), width: PolkaMeasure.shelfPlaceWidth)
                    PolkaPlaceBlock(place: .empty(hint: "Звук загружается"), spoken: "Звук загружается",
                                    clear: polkaGalleryAction("Снять место"), width: PolkaMeasure.shelfPlaceWidth)
                }
            }
            PolkaGallerySample(name: "Play: стоит, играет, нажатое, недоступно") {
                PolkaFlow {
                    PolkaPlayButton(playing: false, title: "Слушать место") {}
                    PolkaPlayButton(playing: true, title: "Пауза") {}
                    PolkaPlayStyle.look(playing: false, state: PolkaControlState(pressed: true)) {
                        PolkaIcon(.play, size: PolkaMeasure.iconShelf)
                    }
                    PolkaPlayButton(playing: false, title: "Слушать место", unavailable: "Звук загружается") {}
                }
            }
            PolkaGallerySample(name: "Набор полки у нот: фраза назад, Play, фраза вперёд (приглушены без своих фраз), повтор, рука, скорость") {
                PolkaFlow {
                    PolkaShelfTransport(previous: .init(title: "Предыдущая фраза", dimmed: true) {},
                                        next: .init(title: "Следующая фраза", dimmed: true) {},
                                        playing: false, playTitle: "Слушать пьесу") {}
                    PolkaShelfIconButton(icon: .loop, title: "Повтор, играть место по кругу", selected: repeating) { repeating.toggle() }
                    PolkaShelfIconButton(icon: .hand, title: "Рука", iconSize: PolkaMeasure.iconShelfEdge) {}
                    PolkaTempo(value: "70 %", caption: nil, name: "Темп", slower: polkaGalleryAction("Медленнее"),
                               faster: polkaGalleryAction("Быстрее"), shelf: true)
                }
            }
            PolkaGallerySample(name: "Кнопки полки значком: обычная, включённая, нажатая, недоступная, фокус") {
                PolkaFlow {
                    PolkaShelfIconButton(icon: .list, title: "Отрезки") {}
                    PolkaShelfIconButton(icon: .wave, title: "Звук записи", selected: true) {}
                    PolkaShelfIconStyle.look(selected: false, state: PolkaControlState(pressed: true)) {
                        PolkaIcon(.bookmark, size: PolkaMeasure.iconShelf)
                    }
                    PolkaShelfIconButton(icon: .bookmark, title: "Закладка", unavailable: "Звук ещё загружается") {}
                    PolkaShelfIconStyle.look(selected: false, state: PolkaControlState(focused: true)) {
                        PolkaIcon(.list, size: PolkaMeasure.iconShelf)
                    }
                }
            }
            PolkaGallerySample(name: "«Отсюда» и «Досюда»; включённое в гнёздах слева от стрелок: «+1 перед местом», метроном") {
                PolkaFlow {
                    edge(.loopin, "Отсюда", lit: false)
                    edge(.loopout, "Досюда", lit: true)
                    PolkaShelfIconButton(icon: .ctx, title: "Такт до места включён", selected: true) {}
                    PolkaShelfIconButton(icon: .metro, title: "Метроном включён", selected: true) {}
                }
            }
        }
        .padding(PolkaSpace.lg)
        .background(PolkaColor.shelf, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .overlay { RoundedRectangle(cornerRadius: PolkaRadius.lg).strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
    }

    private func edge(_ icon: PolkaIconName, _ title: String, lit: Bool) -> some View {
        PolkaShelfIconButton(icon: icon, title: title, selected: lit, pointerHint: "", iconSize: PolkaMeasure.iconShelfEdge) {}
    }
}

struct PolkaGalleryChoices: View {
    @State private var ramp = true
    @State private var phrases = false
    @State private var bars = "dense"
    @State private var turning = "pages"
    @State private var order = "title"
    @State private var composer = "chopin"

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Переключатель: вкл, выкл, недоступно") {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    PolkaToggle(title: "Ускорять по кругу", detail: "Включает повтор места", isOn: $ramp)
                    PolkaToggle(title: "Номера и границы ваших фраз", isOn: $phrases)
                    PolkaToggle(title: "Рисунки, заметки, закраска, закладки", detail: "ваши пометки", isOn: $ramp,
                                unavailable: "Пометки скрыты, пока открыты другие ноты")
                }
            }
            PolkaGallerySample(name: "Строка выбора: выбранное, обычное") {
                VStack(spacing: PolkaSpace.sm) {
                    PolkaChoiceRow(title: "Плотные", detail: "по количеству нот", chosen: bars == "dense") { bars = "dense" }
                    PolkaChoiceRow(title: "Ровные", detail: "одинаковой ширины", chosen: bars == "even") { bars = "even" }
                }
            }
            PolkaGallerySample(name: "Выпадающий список: закрыт, выбрано (откройте касанием)") {
                PolkaFlow {
                    PolkaDropdown(caption: "порядок", options: [
                        PolkaOption(value: "title", title: "По названию"), PolkaOption(value: "composer", title: "По композитору"),
                    ], selection: $order)
                    PolkaDropdown(caption: "композитор", options: [
                        PolkaOption(value: "all", title: "Все"), PolkaOption(value: "chopin", title: "Фредерик Шопен"),
                    ], selection: $composer, marked: composer != "all")
                }
            }
            PolkaGallerySample(name: "Выход из игры с листа: ведите до конца, касание не выходит") {
                PolkaExitSlider(name: "Выйти из игры с листа", slide: "Ведите до конца, чтобы выйти",
                                release: "Отпустите, чтобы выйти") {}
            }
            PolkaGallerySample(name: "Сегменты и шаг на бумаге") {
                PolkaFlow {
                    PolkaSegments(name: "Листать", options: [
                        PolkaOption(value: "pages", title: "Страницами"), PolkaOption(value: "scroll", title: "Лентой"),
                    ], selection: $turning)
                    .fixedSize()
                    PolkaTempo(value: "100 %", caption: nil, name: "Размер нот", slower: polkaGalleryAction("На знак меньше"),
                               faster: polkaGalleryAction("На знак больше"))
                }
            }
        }
    }
}
#endif
