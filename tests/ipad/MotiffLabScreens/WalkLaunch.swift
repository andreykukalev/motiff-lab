/// What the walk launches the app with (`Walk.launch`): in Russian unless the arguments name a language, and what a test
/// changes and the iPad keeps read as its defaults at every launch (the launch's arguments come before what is kept).
enum WalkLaunch {
    /// The half page ahead (`PageViewSettings.aheadKey`).
    static let halfAhead = "-motiff.pageView.halfAhead"

    /// The observation at a piece's first opening turned off (`PolkaObservationSwitch.offKey`).
    static let noObservation = "-motiff.hint.beginning.off"

    /// The arguments of a launch in `theme` with a test's own `asked`: «Вид страницы»'s turning, sizes and half page ahead
    /// (PageViewSettings), «Отсчёт» of a take (TakeSwitch) and the numbers of «Ускорять по кругу» at their defaults, the half page unless `asked` says it; the observation
    /// at a piece's first opening only where `asked` says so, so every other journey sees the strip's line as it always did.
    static func arguments(theme: String, _ asked: [String]) -> [String] {
        let language = asked.contains("-AppleLanguages") ? [] : ["-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        let half = asked.contains(halfAhead) ? [] : [halfAhead, "<false/>"]
        let observation = asked.contains(noObservation) ? [] : [noObservation, "<true/>"]
        return language + ["-motiff.settings", "{\"appearance.theme\" = \"\(theme)\";}",
                           "-motiff.pageView.turning", "pages", "-motiff.polka.pageSize.portrait", "width",
                           "-motiff.polka.pageSize.landscape", "two", "-motiff.countIn", "<false/>",
                           // No ramp's numbers (TempoRamp): its defaults.
                           "-motiff.tempoRamp.shares", "none", "-ml-screens"] + half + observation + asked
    }
}
