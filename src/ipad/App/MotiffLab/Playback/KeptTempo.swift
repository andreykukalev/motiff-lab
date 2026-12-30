import Foundation

/// The exact share builds 1.30 and 1.31 kept on this iPad beside a piece's file, which held a whole percent only. Since 1.32
/// the file holds the share itself (project file 28), so what was kept here is read until the piece is next saved with its
/// tempo and then taken away (`drop`); nothing is kept anew.
enum KeptTempo {
    private static func key(_ piece: String) -> String { "motiff.tempo.\(piece)" }

    /// The share the piece plays at where its file says `share`, within the tempo's limits: a speed over 1.25× becomes
    /// 1.25×. The one kept here counts only while the file says its percent: one written by another iPad since wins.
    static func share(file share: Double, piece: String?, in defaults: UserDefaults = .standard) -> Double {
        if let piece, let kept = defaults.object(forKey: key(piece)) as? Double, TempoShare.range.contains(kept),
           abs(filed(kept) - share) < 0.000_001 { return kept }
        return TempoShare.clamped(share)
    }

    /// The share is in the piece's file now.
    static func drop(piece: String?, in defaults: UserDefaults = .standard) {
        if let piece { defaults.removeObject(forKey: key(piece)) }
    }

    /// What the file of those builds held of `share`: whole percents, 25 at the least.
    private static func filed(_ share: Double) -> Double { max(25, (share * 100).rounded()) / 100 }
}
