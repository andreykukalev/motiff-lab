import Foundation

/// The pieces of this iPad whose online copy another device changed since this iPad last had it: what was changed there is
/// online alone while saving online is off here or a transfer failed, so it is named before the account is deleted
/// (E-account-9). Only told; the sync takes them (`CloudSync`).
struct OnlineEdits {
    let online: OnlineProjects
    let recordsURL: URL
    let account: String?

    /// How many of the pieces `here`; nil when that cannot be read. A piece this iPad never synced is not counted: nothing is
    /// known of how its copies differ.
    func notTaken(here: Set<String>) async -> Int? {
        guard let listing = await online.listing(), listing.resetDue == nil else { return nil }
        let records = SyncRecords.told(to: account, listed: Set(listing.projects.map(\.id)), from: recordsURL)
        var count = 0
        for row in listing.projects where here.contains(row.id) {
            guard let record = records[row.id], let etag = record.etag, record.savedAt != row.savedAt else { continue }
            if record.savedAt == nil {
                // Sent from here last, its time online not known yet (`CloudSync.download`): the ETag says whose it is.
                guard case .success(let fetched) = await online.fetch(row.id) else { return nil }
                if fetched.etag == etag { continue }
            }
            count += 1
        }
        return count
    }
}
