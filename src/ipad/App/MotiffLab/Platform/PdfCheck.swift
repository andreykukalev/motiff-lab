import Foundation

/// What music-core says of a whole PDF once each of its pages was read ("check" of `document.vector`, #1428): how much of its
/// notes this iPad reads. The words beside a piece in the library, the list «iPad прочитает ноты» and «Распознать ноты» all
/// say this one.
struct PdfCheck: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        /// Every page with music is read, or some of them.
        case whole, part
        /// None is: the pages are pictures; or a notation program drew them in a way the reader does not know.
        case scan, unreadable
        /// There is no music in it.
        case text
    }

    /// A page with music that is not read, from 1, and why (`VectorPage.reason`).
    struct Unread: Codable, Equatable, Sendable {
        let page: Int
        let reason: String
    }

    let kind: Kind
    /// The pages read, from 1.
    let read: [Int]
    let unread: [Unread]

    /// The pages with music.
    var pages: Int { read.count + unread.count }

    /// The last page with music, from 1.
    var lastPage: Int { max(1, read.last ?? 1, unread.last?.page ?? 1) }

    var isReadable: Bool { kind == .whole || kind == .part }

    /// The same PDF once its pages, each read, came to no notes together.
    var unjoined: PdfCheck {
        PdfCheck(kind: .unreadable, read: [], unread: (unread + read.map { Unread(page: $0, reason: "join") }).sorted { $0.page < $1.page })
    }
}

extension PdfCheck {
    /// The "check" in a page's answer; nil for any page but the last.
    init?(_ answer: [String: Any]) {
        guard let check = answer["check"] as? [String: Any], let data = try? JSONSerialization.data(withJSONObject: check),
              let read = try? JSONDecoder().decode(PdfCheck.self, from: data) else { return nil }
        self = read
    }
}
