import Foundation

/// A choice of how a piece's notes show and sound, kept on this iPad for each piece by its project id (`prefix` + id), as
/// the notes' view is kept (`ViewStates`), never in the project file or online: a view worked out from the notes. The
/// instrument (`GuitarChoice`, v1.9) and the key (`KeyChoice`, v1.10).
protocol PieceChoice: Codable {
    /// The choice of a piece none was kept for.
    init()
    /// The start of the device's key, before the project id.
    static var prefix: String { get }
}

extension PieceChoice {
    /// The device's key for a piece's choice, by its project id.
    static func key(_ id: String) -> String { prefix + id }

    /// The piece's choice kept on this device; the default when none was, or it cannot be read.
    static func saved(_ id: String, in defaults: UserDefaults = .standard) -> Self {
        guard let data = defaults.data(forKey: key(id)), let choice = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return choice
    }

    /// Keeps the piece's choice on this device.
    func keep(_ id: String, in defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key(id))
    }
}
