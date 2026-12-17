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
                PolkaGalleryFlow {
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
    @State private var hands = "both"
    @State private var repeating = true

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaGallerySample(name: "Блок места: своя фраза, место, нет места, нет места в записи", surface: .shelf) {
                PolkaGalleryFlow {
                    PolkaPlaceBlock(place: .phrase(name: "Тема", bars: "такты 1–8"), spoken: "Такты 1–8, своя фраза «Тема»",
                                    clear: polkaGalleryAction("Снять выделение"), previous: polkaGalleryAction("Предыдущая фраза"),
                                    next: polkaGalleryAction("Следующая фраза"))
                    PolkaPlaceBlock(place: .bars(name: "4 такта", bars: "такты 10–13"), spoken: "Такты 10–13",
                                    clear: polkaGalleryAction("Снять выделение"))
                    PolkaPlaceBlock(place: .empty(hint: "Коснитесь такта, чтобы выбрать место"),
                                    spoken: "Коснитесь такта, чтобы выбрать место", clear: polkaGalleryAction("Снять выделение"))
                    PolkaPlaceBlock(place: .sound(name: "с 0:42", detail: "запись, 3:18"), spoken: "Звук с 0:42, запись, 3:18",
                                    clear: polkaGalleryAction("Снять выделение"))
                }
            }
            PolkaGallerySample(name: "Play: пауза, играет, нажатое, недоступно", surface: .shelf) {
                PolkaGalleryFlow {
                    PolkaPlayButton(playing: false, title: "Слушать место") {}
                    PolkaPlayButton(playing: true, title: "Пауза") {}
                    PolkaPlayStyle.look(state: PolkaControlState(pressed: true)) { PolkaIcon(.play, size: PolkaMeasure.iconShelf) }
                    PolkaPlayButton(playing: false, title: "Слушать место", unavailable: "Звук загружается") {}
                }
            }
            PolkaGallerySample(name: "Элементы полки: выбранное, обычное, нажатое, недоступное, фокус", surface: .shelf) {
                PolkaGalleryFlow {
                    PolkaShelfItem(icon: .loop, title: "Повтор", selected: repeating) { repeating.toggle() }
                    PolkaShelfItem(icon: .ctx, title: "±1 такт", spoken: "±1 такт, слушать с тактом до и после") {}
                    PolkaShelfItem(icon: .join, title: "+ дальше", spoken: "+ дальше, присоединить следующую фразу") {}
                    PolkaShelfItemStyle.look(selected: false, state: PolkaControlState(pressed: true)) {
                        PolkaShelfItemFace(icon: .metro, title: "Метроном", selected: false)
                    }
                    PolkaShelfItem(icon: .tools, title: "Инструменты", unavailable: "Выберите место, чтобы открыть инструменты") {}
                    PolkaShelfItemStyle.look(selected: false, state: PolkaControlState(focused: true)) {
                        PolkaShelfItemFace(icon: .ask, title: "Спросить", selected: false)
                    }
                }
            }
            PolkaGallerySample(name: "Кнопки полки со словами: обычная, главная, нажатая, недоступная", surface: .shelf) {
                PolkaGalleryFlow {
                    PolkaShelfButton(title: "Метка", spoken: "Метка: отметить место, где сейчас звук") {}
                    PolkaShelfButton(title: "Звук", spoken: "Звук записи: скорость, пауза между повторами и высота", prominent: true) {}
                    PolkaShelfButtonStyle.look(prominent: false, state: PolkaControlState(pressed: true)) { Text("Метка") }
                    PolkaShelfButton(title: "Метка", unavailable: "Звук ещё загружается") {}
                }
            }
            PolkaGallerySample(name: "Кнопки полки значком: обычная, подсвеченная, недоступная", surface: .shelf) {
                PolkaGalleryFlow {
                    PolkaShelfIconButton(icon: .loopin, title: "Отсюда", hint: "Начало отрезка в 0:16,2, где курсор") {}
                    PolkaShelfIconButton(icon: .loopout, title: "Досюда", selected: true) {}
                    PolkaShelfIconButton(icon: .loopin, title: "Отсюда", unavailable: "Звук ещё загружается") {}
                }
            }
            PolkaGallerySample(name: "Темп и сегменты", surface: .shelf) {
                PolkaGalleryFlow {
                    PolkaTempo(value: "75 %", caption: "темп", name: "Темп", slower: polkaGalleryAction("Медленнее"),
                               faster: polkaGalleryAction("Быстрее"))
                    PolkaTempo(value: "40 %", caption: "темп", name: "Темп", slower: polkaGalleryAction("Медленнее"),
                               faster: polkaGalleryAction("Быстрее"), canSlow: false)
                    PolkaSegments(name: "Какая рука звучит", options: [
                        PolkaOption(value: "left", title: "Левая"), PolkaOption(value: "both", title: "Обе"),
                        PolkaOption(value: "right", title: "Правая"),
                    ], selection: $hands, surface: .shelf)
                    .fixedSize()
                }
            }
        }
        .padding(PolkaSpace.lg)
        .background(PolkaColor.ledge, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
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
                    PolkaToggle(title: "Ускоряться с каждым кругом", detail: "Включает повтор места", isOn: $ramp)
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
                PolkaGalleryFlow {
                    PolkaDropdown(caption: "порядок", options: [
                        PolkaOption(value: "title", title: "По названию"), PolkaOption(value: "composer", title: "По композитору"),
                    ], selection: $order)
                    PolkaDropdown(caption: "композитор", options: [
                        PolkaOption(value: "all", title: "Все"), PolkaOption(value: "chopin", title: "Фредерик Шопен"),
                    ], selection: $composer, marked: composer != "all")
                }
            }
            PolkaGallerySample(name: "Сегменты и шаг на бумаге") {
                PolkaGalleryFlow {
                    PolkaSegments(name: "Листать", options: [
                        PolkaOption(value: "pages", title: "Страницами"), PolkaOption(value: "scroll", title: "Лентой"),
                    ], selection: $turning)
                    .fixedSize()
                    PolkaTempo(value: "100 %", caption: nil, name: "Размер нот", slower: polkaGalleryAction("На знак меньше"),
                               faster: polkaGalleryAction("На знак больше"), surface: .paper)
                }
            }
        }
    }
}
#endif
