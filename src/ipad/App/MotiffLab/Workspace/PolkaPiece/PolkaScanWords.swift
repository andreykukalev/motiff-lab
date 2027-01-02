import Foundation

/// What is said of a PDF's pages with the scan server (canvas B-77, B-78, B-140; behaviour 4.12.5): why they came to nothing, what stands
/// in the way of sending them, and how long is left.
enum PolkaScanWords {
    /// Why no notes came. The server's own words are in English and about files, so they are not shown.
    static func why(_ problem: ScanProblem, _ text: UIText) -> String {
        switch problem {
        case .server, .unreadableAnswer, .notJoined: text["polkaPdf.scan.why.unread"]
        case .noneRead: text["polkaPdf.scan.why.none"]
        case .notAScanServer: text["scan.unreachableHosted"]
        default: problem.text(text)
        }
    }

    /// What sending needs first: a scan server in this build, an account, then Pro; nil when it works.
    @MainActor
    static func blocker(_ account: Account, _ text: UIText) -> String? {
        let hosted = ScanServer.hosted(account)
        guard let address = ScanServer.shared.address(hosted: hosted) else { return text["polkaPdf.scan.noServer"] }
        guard address == hosted else { return nil }
        if account.player == nil { return text["polkaPdf.scan.signIn"] }
        return account.allows(.scan) ? nil : text["polkaPdf.scan.pro"]
    }

    /// «Прочитано 1 из 3 · осталось около 2 минут»; while the server wakes or there is no connection, that.
    static func progress(_ sent: ScanJobStatus, _ text: UIText) -> String {
        if sent.state == "offline" { return text["polkaPdf.scan.offline"] }
        if sent.state == "waking" { return text["polkaPdf.scan.waking"] }
        let progress = sent.progress
        let read = text.format("polkaPdf.scan.read", String(progress.done), String(progress.pages))
        guard let left = progress.told, left > 0 else { return read }
        return read + " · " + text.count("polkaPdf.scan.left", left)
    }

    /// Where one page is, and its words.
    static func state(of page: ScanJobStatus.Page, _ text: UIText) -> (state: PageState, words: String) {
        let engines = page.engines.values
        if !engines.isEmpty, page.finished {
            return engines.contains("read") ? (.read, text["polkaPdf.scan.page.read"]) : (.unread, text["polkaPdf.scan.page.unread"])
        }
        return engines.contains { $0 != "waiting" } ? (.reading, text["polkaPdf.scan.page.reading"]) : (.waiting, text["polkaPdf.scan.page.waiting"])
    }

    enum PageState { case waiting, reading, read, unread }
}
