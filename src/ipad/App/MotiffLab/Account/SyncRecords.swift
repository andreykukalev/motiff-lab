import Foundation

/// What this iPad knows of one project's online copy (version 0.2 sync), kept beside the projects and never in the project
/// file: the ETag and save time of the online copy it last saw, the hash of the project file as it was then, whether
/// the online copy was seen deleted or found no room in a free account, and whether the player deleted the piece here.
struct SyncRecord: Codable, Equatable, Sendable {
    var etag: String?
    var savedAt: String?
    var hash: String?
    var deletedOnline = false
    var overQuota = false
    /// The player deleted the piece here (the library's Delete, v1.6 c-17b): the next pass deletes its online copy with the
    /// ETag above, unless it changed online since (`project.sync` "deleteOnline"). Optional, so that the records an earlier
    /// build wrote, without it, still read: a key missing for a plain field makes the whole file unreadable.
    var deletedHere: Bool?
    /// The hash of the project file the API refused as too large to keep online, sent again only once it changes here. Apart from
    /// `hash`, which says what both sides agreed on: that is still the copy before. Optional as `deletedHere` is.
    var tooLarge: String?
    /// The account the online copy is of (`Account.accountId`): said to another one, the record holds only as `told` has it.
    /// Optional as `deletedHere` is; a record with none is of the account signed in when it is next saved.
    var account: String?

    /// The iPad synced it before: it saw the online copy, or saw it deleted.
    var known: Bool { etag != nil || deletedOnline }
}

/// The records, by project id, in one file in Application Support (not in Documents, so the Files app does not show it),
/// one file for each server environment: sync.json for Main, sync-test.json for Test (`ServerEnvironment`).
enum SyncRecords {
    static var url: URL {
        EnvironmentSetup.current().syncRecordsURL
    }

    static func load(from url: URL = url) -> [String: SyncRecord] {
        guard let data = try? Data(contentsOf: url) else { return [:] }
        // Records that cannot be read are no records: the next pass compares the two copies and keeps both.
        return (try? JSONDecoder().decode([String: SyncRecord].self, from: data)) ?? [:]
    }

    static func save(_ records: [String: SyncRecord], to url: URL = url) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(records) { try? data.write(to: url, options: .atomic) }
    }
}

/// Whose online copies the sync's records are of (`SyncRecord.account`, `PlaylistsSyncRecord.account`): one iPad, one
/// library, and another account may sign in. A record of the account before says nothing true of the next one's copies:
/// taken for theirs, an older online copy would be written over what was changed here since (E-sync-8). The sync itself
/// is `CloudSync`'s and `PlaylistsSync`'s.
extension SyncRecord {
    /// What the record says to `account`, which lists the piece online or not. Of another account: nothing where the piece
    /// is listed, so the two copies are compared and merged; else that it is not online and was not sent, so it goes to
    /// this account only once it changes here, as a piece deleted online does (E-settings-5).
    func told(to account: String?, listed: Bool) -> SyncRecord? {
        guard let account, let owner = self.account, owner != account else { return self }
        return listed || !known ? nil : SyncRecord(hash: hash, deletedOnline: true)
    }

    /// The record as it is saved: of `account` unless it is already someone's.
    func of(_ account: String?) -> SyncRecord {
        var record = self
        record.account = record.account ?? account
        return record
    }
}

extension SyncRecords {
    /// The records as they hold for `account`, `listed` the pieces it has online.
    static func told(to account: String?, listed: Set<String>, from url: URL) -> [String: SyncRecord] {
        var records = load(from: url)
        for (id, record) in records { records[id] = record.told(to: account, listed: listed.contains(id)) }
        return records
    }
}

extension PlaylistsSyncRecord {
    /// As `SyncRecord.told`, for the one playlists document.
    func told(to account: String?, listed: Bool) -> PlaylistsSyncRecord {
        guard let account, let owner = self.account, owner != account else { return self }
        return listed || !known ? PlaylistsSyncRecord() : PlaylistsSyncRecord(base: base, deletedOnline: true)
    }
}
