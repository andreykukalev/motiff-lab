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
        Kind(kind: .quiet, name: "Тихая кнопка", words: "Очистить"),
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
            PolkaGallerySample(name: "Место в центре: своя фраза с панелью, длинное имя, такты, что звучит, фраза и строка у курсора, проба черновика, слова") {
                PolkaFlow {
                    PolkaPlaceBlock(place: .place(bars: "Такты 1–8", under: .name("Тема")), spoken: "Выбрано: такты 1–8, своя фраза «Тема»",
                                    clear: polkaGalleryAction("Снять место"),
                                    flag: PolkaPlaceBlock.Flag(on: true, press: polkaGalleryAction("Убрать из закладок: Тема")),
                                    panel: PolkaAction(title: "Настройки места") { panelOpen.toggle() }, panelOpen: panelOpen)
                    PolkaPlaceBlock(place: .place(bars: "Такты 9–16", under: .name("светлая середина")), spoken: "Выбрано: такты 9–16, своя фраза «светлая середина»",
                                    clear: polkaGalleryAction("Снять место"), panel: polkaGalleryAction("Настройки места"))
                    PolkaPlaceBlock(place: .place(bars: "Такты 10–13", under: nil), spoken: "Выбрано: такты 10–13",
                                    clear: polkaGalleryAction("Снять место"), flag: PolkaPlaceBlock.Flag(on: false, press: polkaGalleryAction("Добавить в закладки: 10–13")),
                                    panel: polkaGalleryAction("Настройки места"))
                    PolkaPlaceBlock(place: .place(bars: "Такты 4.3–8", under: .said("звучат аккорды")), spoken: "Выбрано: фраза 2, звучат аккорды",
                                    clear: polkaGalleryAction("Снять место"), panel: polkaGalleryAction("Настройки места"))
                    PolkaPlaceBlock(place: .offered(bars: "Такты 4.3–8", under: .name("Фраза 2")), spoken: "Фраза 2. Взять в работу") {}
                    PolkaPlaceBlock(place: .offered(bars: "Такты 101–108", under: .said("Строка")), spoken: "Строка, такты 101–108. Взять в работу") {}
                    PolkaPlaceBlock(place: .bars(name: "проба 1", bars: "9–23"), spoken: "Звучит: проба 1", panel: polkaGalleryAction("Строки листа"))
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
                    PolkaShelfIconButton(icon: .tools, title: "Инструменты", size: CGSize(width: PolkaSize.shelfIcon, height: PolkaSize.reach),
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
            PolkaGallerySample(name: "Слева от стрелки: «+1 перед местом»") {
                PolkaFlow {
                    PolkaShelfIconButton(icon: .ctx, title: "Такт до места включён", selected: true) {}
                }
            }
        }
        .padding(PolkaSpace.lg)
        .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .overlay { RoundedRectangle(cornerRadius: PolkaRadius.md).strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
    }

    private func tempo(caption: String, compact: Bool) -> some View {
        PolkaTempo(value: "♪ = 101", caption: caption, captionIcon: .stopwatch, name: "Темп", slower: polkaGalleryAction("Медленнее"),
                   faster: polkaGalleryAction("Быстрее"), look: .shelf, compact: compact)
    }
}

struct PolkaGalleryChoices: View {
    @State private var ramp = true
    @State private var fits = true
    @State private var phrases = false
    @State private var bars = "dense"
    @State private var turning = "pages"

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
                    PolkaToggle(icon: .pdf, title: "Держать PDF на этом iPad", isOn: $phrases)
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
            PolkaGallerySample(name: "Знаки стопки: лежит, не лежит, положить нельзя; число у заголовка") {
                PolkaFlow {
                    PolkaIcon(.stopkaLezhit, size: PolkaMeasure.iconShelf)
                    PolkaIcon(.stopkaDobavit, size: PolkaMeasure.iconShelf)
                    PolkaIcon(.stopkaDobavit, size: PolkaMeasure.iconShelf, flat: true).foregroundStyle(PolkaColor.nodata)
                    PolkaNumberPlate(number: 2)
                }
            }
            PolkaGallerySample(name: "Карандаш внизу: знак с цветом, ластик, назад, кнопки панели") {
                PolkaFlow {
                    PolkaFootSign(icon: .pencil, colour: PolkaColor.pencil, title: "Карандаш", open: false) {}
                    PolkaFootSign(icon: .eraser, title: "Ластик", open: false) {}
                    PolkaFootStep(icon: .undo, title: "Отменить") {}
                    PolkaFootTool(icon: .pencil, title: "Карандаш", chosen: true) {}
                    PolkaFootTool(icon: .marker, title: "Маркер", chosen: false) {}
                    PolkaUpright(height: PolkaMeasure.footGroupRule)
                    PolkaFootTool(icon: .up, title: "Меню") {}
                }
            }
            PolkaGallerySample(name: "Плашки над списком: порядок, обычная, включённый фильтр, кнопка") {
                PolkaFlow(spacing: PolkaSpace.sm) {
                    PolkaOvalMenu(caption: "Порядок", value: "По названию", icon: .sort, options: [PolkaOption(value: 0, title: "По названию")], selection: .constant(0))
                    PolkaOvalMenu(caption: "Композитор", value: "все", options: [PolkaOption(value: 0, title: "Все")], selection: .constant(0))
                    PolkaOvalMenu(caption: "Композитор", value: "Фредерик Шопен", on: true, options: [PolkaOption(value: 0, title: "Фредерик Шопен")], selection: .constant(0))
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
                    PolkaCard {
                        PolkaTempo(value: "0", caption: nil, name: "Октава", slower: polkaGalleryAction("Октавой ниже"), faster: polkaGalleryAction("Октавой выше"), look: .card)
                    }
                    .fixedSize()
                }
            }
        }
    }
}
#endif
