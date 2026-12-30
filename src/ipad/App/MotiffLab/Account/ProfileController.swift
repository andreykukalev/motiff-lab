import Combine
import UIKit

/// The profile being edited (Andrei, 2026-11-06): the name typed and the photo chosen, from the profile the account
/// has, and their save with the account. `PolkaProfileDialog` shows it and sends the player's taps here.
@MainActor
final class ProfileController: ObservableObject {
    /// What the editor says under it: a picture that could not be read, or why the profile was not saved.
    enum Message: Equatable {
        case photoUnreadable
        case notSaved(String)
    }

    /// The longest name kept.
    static let longestName = 60

    /// The name typed, cut at the longest name kept.
    @Published var name: String {
        didSet {
            if name.count > Self.longestName { name = String(name.prefix(Self.longestName)) }
        }
    }
    /// The photo chosen, as a data URL of its middle square; nil for none.
    @Published private(set) var photo: String?
    @Published private(set) var message: Message?
    @Published private(set) var saving = false
    /// What was saved here last; nil before the first save.
    @Published private(set) var kept: PlayerProfile?

    /// Keeps the profile (no name clears it) with the account, given what it was edited from; nil when kept, else why not in
    /// the player's words.
    private let keep: @MainActor (PlayerProfile, _ opened: PlayerProfile?) async -> String?
    /// What the editing began from: what the account had, then what was saved here last.
    private var opened: PlayerProfile?
    /// Counts the photos chosen and removed, so only the latest choice is shown (E-settings-3).
    private var choices = 0

    init(profile: PlayerProfile?, keep: @escaping @MainActor (PlayerProfile, _ opened: PlayerProfile?) async -> String?) {
        self.keep = keep
        opened = profile
        name = profile?.name ?? ""
        photo = profile?.photo
    }

    /// The profile as it would be saved: no name when it is only spaces.
    var edited: PlayerProfile {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return PlayerProfile(name: trimmed.isEmpty ? nil : trimmed, photo: photo)
    }

    /// The picture `load` reads, cut to its middle square; a picture that cannot be read says so. A picture chosen or
    /// removed while it loads wins over it.
    func choosePhoto(_ load: @MainActor () async -> Data?) async {
        choices += 1
        let choice = choices
        let data = await load()
        guard choice == choices else { return }
        if let data, let image = UIImage(data: data), let square = PlayerProfile.squarePhoto(image) {
            photo = square
            message = nil
        } else {
            message = .photoUnreadable
        }
    }

    func removePhoto() {
        choices += 1
        photo = nil
    }

    /// Saves the name and the photo: `kept` once they are, else `message`. One save at a time: a tap while one is under way
    /// saves nothing more (E-settings-2).
    func save() async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        let edited = edited
        if let problem = await keep(edited, opened) {
            message = .notSaved(problem)
            return
        }
        message = nil
        (opened, kept) = (edited, edited)
    }
}

extension PlayerProfile {
    /// This profile, edited from `opened`, as it is saved over the one kept `now`: what the player did not touch stays as it
    /// is now.
    func over(_ now: PlayerProfile?, since opened: PlayerProfile?) -> PlayerProfile {
        PlayerProfile(name: name == opened?.name ? now?.name : name, photo: photo == opened?.photo ? now?.photo : photo)
    }
}
