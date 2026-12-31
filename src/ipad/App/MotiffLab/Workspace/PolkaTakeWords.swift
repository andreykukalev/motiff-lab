import Foundation

/// How a take is named and told of: «Дубль 3», «сегодня, 0:19», «сегодня, 0:19 · 5–6» (canvas TL-02, O-03). Pure.
extension PolkaTakes {
    nonisolated static func name(_ take: Take, _ text: UIText) -> String { text.format("polkaPiece.takes.number", String(take.number ?? 1)) }

    /// «Дубль 3 удалён», with «Вернуть».
    nonisolated static func removed(_ take: Take, _ text: UIText) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text.format("polkaPiece.takes.removed", String(take.number ?? 1)), offer: .putTakeBack)
    }

    /// The line under a take's name: the day, how long it is, that the metronome clicked, and the stretch where it is not the chosen place's.
    nonisolated static func told(_ take: Take, stretch: String?, now: Date = Date(), calendar: Calendar = .current, _ text: UIText) -> String {
        let length = text.format("polkaPiece.takes.when", day(take.recorded, now: now, calendar: calendar, text), SourceLayers.duration(take.milliseconds))
        return [take.click == nil ? length : text.format("polkaPiece.takes.withMetronome", length), stretch].compactMap { $0 }.joined(separator: " · ")
    }

    /// What a take that is not the chosen place's own is captioned with (O-03; kit rules 108): the own
    /// phrase or part its stretch is exactly, «Часть 2а», else its bars, «5–6» (`spoken`: in words); one with no end the bar it begins at, «с 6.», one over the
    /// PDF its page. The stretch is the
    /// take's own, as it was played: a phrase boundary moved later changes no take. Nil while the beats are not read.
    nonisolated static func stretch(of take: Take, phrases: PiecePhrases?, beats: BarBeats, _ text: UIText) -> (shown: String, spoken: String)? {
        if let page = take.page {
            return page > 0 ? (text.format("polkaPiece.takes.page", String(page)), text.format("polkaPiece.takes.page.spoken", String(page))) : ("PDF", "PDF")
        }
        guard take.end > take.onset else {
            let start = Double(take.onset)
            guard let bar = beats.bars.last(where: { $0.start <= start })?.number else { return nil }
            return from(bar: bar, text)
        }
        let span = Double(take.onset)..<Double(take.end)
        guard let address = beats.address(of: span) else { return nil }
        let own = phrases?.place(selected: span)
        let shown = PlaceName.of(own, at: address, titled: false, text).name
        return (shown, own?.kind(text) ?? address.words(text))
    }

    /// Where a take with no place chosen begins: «с 6.», in the pickup «с затакта».
    nonisolated static func from(bar: Int, _ text: UIText) -> (shown: String, spoken: String) {
        guard bar > 0 else { return (text["polkaPiece.takes.from.pickup"], text["polkaPiece.takes.from.pickup"]) }
        return (text.format("polkaPiece.takes.from", barsSpan(bar, bar, pickupBeat: nil)), text.format("polkaPiece.takes.from.spoken", String(bar)))
    }

    /// The same as what a take would be of: «с 6., где курсор».
    nonisolated static func atCursor(bar: Int, _ text: UIText) -> (shown: String, spoken: String) {
        let from = from(bar: bar, text)
        return (text.format("polkaPiece.takes.atCursor", from.shown), text.format("polkaPiece.takes.atCursor", from.spoken))
    }

    /// The day a take was recorded: «сегодня», «вчера», «19 дек.».
    nonisolated static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current, _ text: UIText) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return text["polkaPiece.takes.day.today"] }
        if yesterday(date, now: now, calendar: calendar) { return text["polkaPiece.takes.day.yesterday"] }
        return written(date, "dMMM", calendar, text)
    }

    /// When something was recorded or said, with the time: «Сегодня, 00:41», «Вчера, 21:15», «19 дек., 22:10».
    nonisolated static func when(_ date: Date, now: Date = Date(), calendar: Calendar = .current, _ text: UIText) -> String {
        let time = written(date, "HHmm", calendar, text)
        if calendar.isDate(date, inSameDayAs: now) { return text.format("polkaPiece.takes.today", time) }
        if yesterday(date, now: now, calendar: calendar) { return text.format("polkaPiece.takes.yesterday", time) }
        return text.format("polkaPiece.takes.when", written(date, "dMMM", calendar, text), time)
    }

    private nonisolated static func yesterday(_ date: Date, now: Date, calendar: Calendar) -> Bool {
        calendar.date(byAdding: .day, value: -1, to: now).map { calendar.isDate(date, inSameDayAs: $0) } ?? false
    }

    private nonisolated static func written(_ date: Date, _ template: String, _ calendar: Calendar, _ text: UIText) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: text.language == "ru" ? "ru_RU" : "en_GB")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    /// Seconds in words, as VoiceOver says them: «1 минута 5 секунд».
    nonisolated static func spoken(_ seconds: Int, _ text: UIText) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide).locale(Locale(identifier: text.language)))
    }
}

extension TakeRun.Stage {
    /// The whole seconds of the take at `now`; nil where none is on.
    func seconds(at now: Date) -> Int? {
        switch self {
        case .recording(let since): max(Int(now.timeIntervalSince(since)), 0)
        case .paused(let at): Int(at)
        case .none, .preparing, .counting: nil
        }
    }
}
