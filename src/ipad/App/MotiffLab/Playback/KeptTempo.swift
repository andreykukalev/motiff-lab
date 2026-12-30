import Foundation

/// The exact share each piece was left at, kept on this iPad beside the piece's file, which holds a whole percent only: a
/// build before 1.30 refuses a file with more. It counts only while the file still says the same percent: one written by
/// another iPad since wins. It goes into the file with the file's change of 1.32.
enum KeptTempo {
    private static func key(_ piece: String) -> String { "motiff.tempo.\(piece)" }

    /// The share the piece plays at where its file says `percent`, within the tempo's limits: a speed over 1.25× becomes 1.25×.
    static func share(filePercent percent: Int, piece: String?, in defaults: UserDefaults = .standard) -> Double {
        if let piece, let kept = defaults.object(forKey: key(piece)) as? Double, TempoShare.range.contains(kept),
           TempoShare.filePercent(kept) == percent { return kept }
        return TempoShare.clamped(TempoShare.share(percent))
    }

    /// Keeps `share` for the piece; nothing for a piece with no id yet.
    static func keep(_ share: Double, piece: String?, in defaults: UserDefaults = .standard) {
        if let piece { defaults.set(share, forKey: key(piece)) }
    }
}
