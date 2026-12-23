import Foundation

/// The pieces of this iPad whose online copy may hold what another device changed and this iPad does not have: that is
/// online alone while saving online is off here or a transfer failed, so it is named before the account is deleted
/// (E-account-9). Only told; the sync takes them (`CloudSync`).
struct OnlineEdits {
    let online: OnlineProjects
    let recordsURL: URL
    let account: String?

    /// How many of the pieces `here`, their files by id; nil when that cannot be read. By the ETag and the save time this iPad
    /// last had; a piece it has none of (downloaded or saved while saving online is off) counts when its copies differ.
    func notTaken(here: [String: URL]) async -> Int? {
        guard let listing = await online.listing(), listing.resetDue == nil else { return nil }
        let records = SyncRecords.told(to: account, listed: Set(listing.projects.map(\.id)), from: recordsURL)
        var count = 0
        for row in listing.projects {
            guard let file = here[row.id] else { continue }
            let record = records[row.id]
            if let record, record.etag != nil, let saved = record.savedAt {
                if saved != row.savedAt { count += 1 }
                continue
            }
            guard case .success(let fetched) = await online.fetch(row.id) else { return nil }
            if let etag = record?.etag {
                // Sent from here last, its time online not known yet (`CloudSync.download`): the ETag says whose it is.
                if fetched.etag != etag { count += 1 }
            } else if await !same(fetched.data, file) {
                count += 1
            }
        }
        return count
    }

    /// Whether the file here goes online as the copy fetched already is.
    private func same(_ fetched: Data, _ file: URL) async -> Bool {
        guard let data = try? Data(contentsOf: file) else { return false }
        return await CloudSync.onlineCopy(of: data).map { Data($0.utf8) } == fetched
    }
}
