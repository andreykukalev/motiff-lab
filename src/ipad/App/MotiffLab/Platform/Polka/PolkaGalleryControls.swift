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
            PolkaGallerySample(name: "Место в центре: своя фраза с панелью, длинное имя, такты, что звучит, фраза и строка у курсора, отрезок записи, слова") {
                PolkaFlow {
                    PolkaPlaceBlock(place: .phrase(name: "Тема", bars: "1–8"), spoken: "Выбрано: такты 1–8, своя фраза «Тема»",
                                    clear: polkaGalleryAction("Снять место"),
                                    flag: PolkaPlaceBlock.Flag(on: true, press: polkaGalleryAction("Убрать из закладок: Тема")),
                                    panel: PolkaAction(title: "Настройки места") { panelOpen.toggle() }, panelOpen: panelOpen)
                    PolkaPlaceBlock(place: .phrase(name: "светлая середина", bars: "9–16"), spoken: "Выбрано: такты 9–16, своя фраза «светлая середина»",
                                    clear: polkaGalleryAction("Снять место"), panel: polkaGalleryAction("Настройки места"))
                    PolkaPlaceBlock(place: .bars(name: "10–13", bars: "такты"), spoken: "Выбрано: такты 10–13",
                                    clear: polkaGalleryAction("Снять место"), flag: PolkaPlaceBlock.Flag(on: false, press: polkaGalleryAction("Добавить в закладки: 10–13")),
                                    panel: polkaGalleryAction("Настройки места"))
                    PolkaPlaceBlock(place: .phrase(name: "Фраза 2", bars: "4.3–8"), spoken: "Выбрано: фраза 2, звучат аккорды",
                                    clear: polkaGalleryAction("Снять место"), panel: polkaGalleryAction("Настройки места"),
                                    state: "звучат аккорды")
                    PolkaPlaceBlock(place: .offered(name: "Фраза 2", bars: "4.3–8", own: true), spoken: "Фраза 2. Взять в работу") {}
                    PolkaPlaceBlock(place: .offered(name: "Строка", bars: "101–108", own: false), spoken: "Строка, такты 101–108. Взять в работу") {}
                    PolkaPlaceBlock(place: .bars(name: "13,4 с", bars: "0:12,4–0:25,8"), spoken: "Выбрано: отрезок записи с 0:12,4 по 0:25,8",
                                    clear: polkaGalleryAction("Снять место"))
                    PolkaPlaceBlock(place: .words("Отрезок не задан"), spoken: "Отрезок не задан")
                }
            }
            PolkaGallerySample(name: "Стрелки: к фразе 1, к фразе 3, некуда, у записи; темп: доля, разгон, число одно") {
                PolkaFlow {
                    PolkaShelfArrow(way: .back, title: "Предыдущая фраза", leads: ("1", "Фраза 1, такты 1–4")) {}
                    PolkaShelfArrow(way: .forward, title: "Следующая фраза", leads: ("3", "Фраза 3, такты 9–15")) {}
                    PolkaShelfArrow(way: .back, title: "Предыдущая фраза", why: "Своих фраз нет") {}
                    PolkaShelfArrow(way: .forward, title: "Следующий отрезок") {}
                    tempo(caption: "(0.7×)", compact: false)
                    tempo(caption: "до 144", compact: false)
                    tempo(caption: "(0.7×)", compact: true)
                }
            }
            PolkaGallerySample(name: "Круглая кнопка звука в диалоге: стоит, играет, нажатая, недоступная") {
                PolkaFlow {
                    PolkaPlayButton(playing: false, title: "Слушать") {}
                    PolkaPlayButton(playing: true, title: "Пауза") {}
                    PolkaPlayStyle.look(playing: false, state: PolkaControlState(pressed: true)) {
                        PolkaIcon(.play, size: PolkaMeasure.iconShelf)
                    }
                    PolkaPlayButton(playing: false, title: "Слушать", unavailable: "Звук загружается") {}
                }
            }
            PolkaGallerySample(name: "Кнопки полки значком: звук, повтор, включённая, тихая с края, нажатая, недоступная, фокус") {
                PolkaFlow {
                    PolkaShelfIconButton(icon: .play, title: "Слушать пьесу") {}
                    PolkaShelfIconButton(icon: .loop, title: "Повтор, играть место по кругу", selected: repeating) { repeating.toggle() }
                    PolkaShelfIconButton(icon: .metro, title: "Метроном", selected: true) {}
                    PolkaShelfIconButton(icon: .tools, title: "Инструменты", size: CGSize(width: PolkaShelfMeasure.edgeWidth, height: PolkaSize.reach),
                                         iconSize: PolkaMeasure.iconShelfQuiet, quiet: true) {}
                    PolkaShelfIconStyle.look(selected: false, state: PolkaControlState(pressed: true)) {
                        PolkaIcon(.bookmark, size: PolkaMeasure.iconShelf)
                    }
                    PolkaShelfIconButton(icon: .bookmark, title: "Закладка", unavailable: "Звук ещё загружается") {}
                    PolkaShelfIconStyle.look(selected: false, state: PolkaControlState(focused: true)) {
                        PolkaIcon(.list, size: PolkaMeasure.iconShelf)
                    }
                }
            }
            PolkaGallerySample(name: "«Отсюда» и «Досюда»; слева от стрелки: «+1 перед местом»") {
                PolkaFlow {
                    edge(.loopin, "Отсюда", lit: false)
                    edge(.loopout, "Досюда", lit: true)
                    PolkaShelfIconButton(icon: .ctx, title: "Такт до места включён", selected: true) {}
                }
            }
        }
        .padding(PolkaSpace.lg)
        .background(PolkaColor.shelf, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .overlay { RoundedRectangle(cornerRadius: PolkaRadius.lg).strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
    }

    private func tempo(caption: String, compact: Bool) -> some View {
        PolkaTempo(value: "♪ = 101", caption: caption, captionIcon: .stopwatch, name: "Темп", slower: polkaGalleryAction("Медленнее"),
                   faster: polkaGalleryAction("Быстрее"), look: .shelf, compact: compact)
    }

    private func edge(_ icon: PolkaIconName, _ title: String, lit: Bool) -> some View {
        PolkaShelfIconButton(icon: icon, title: title, selected: lit, pointerHint: "", iconSize: PolkaMeasure.iconShelfEdge) {}
    }
}

struct PolkaGalleryChoices: View {
    @State private var ramp = true
    @State private var fits = true
    @State private var phrases = false
    @State private var bars = "dense"
    @State private var turning = "pages"
    @State private var order = "title"

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Масштаб с «Авто»") {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaAutoButton(title: "Авто", hint: "Подобрать лучший вид", isOn: fits) { fits = true }
                    PolkaZoomCount(amount: PolkaZoomAmount(number: "4", word: "октавы"), name: "Сколько октав видно",
                                   fewer: PolkaAction(title: "Сколько октав видно: меньше") { fits = false },
                                   more: PolkaAction(title: "Сколько октав видно: больше") { fits = false }, canLessen: false)
                }
            }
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
                }
            }
            PolkaGallerySample(name: "Овалы над списком: обычный, включённый фильтр, сегменты, кнопка") {
                PolkaFlow(spacing: PolkaSpace.sm) {
                    PolkaOvalMenu(caption: "Композитор", value: "все") {}
                    PolkaOvalMenu(caption: "Композитор", value: "Фредерик Шопен", on: true) {}
                    PolkaSegments(name: "Вид списка", options: [
                        PolkaOption(value: "dense", title: "Подробно"), PolkaOption(value: "even", title: "Кратко"),
                    ], selection: $bars, oval: true)
                    .fixedSize()
                    Button("Выбрать") {}.buttonStyle(PolkaOvalStyle())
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
                    PolkaTempo(value: "100 %", caption: nil, name: "Размер страницы", slower: polkaGalleryAction("На знак меньше"),
                               faster: polkaGalleryAction("На знак больше"))
                }
            }
        }
    }
}
#endif
