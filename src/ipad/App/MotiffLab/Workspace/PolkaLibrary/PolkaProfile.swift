import PhotosUI
import SwiftUI

/// The player's photo in a circle, or their initials (canvas B-97); the account's icon while neither is known.
struct PolkaProfilePhoto: View {
    let photo: String?
    let name: String?

    var body: some View {
        Group {
            if let image = PlayerProfile.image(photo) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                let initials = PolkaAccountWords.initials(name)
                ZStack {
                    PolkaColor.surface3
                    if initials.isEmpty {
                        PolkaIcon(.user, size: PolkaMeasure.iconLarge)
                    } else {
                        // Two letters in a circle of a fixed size: no text to read, so they do not grow with the system's.
                        Text(initials).font(PolkaType.titlePanel.fixedFont)
                    }
                }
                .foregroundStyle(PolkaColor.ink)
            }
        }
        .frame(width: PolkaMeasure.profilePhoto, height: PolkaMeasure.profilePhoto)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// «Имя и фото» (brief 4.1.20; the button is canvas B-97's, the dialog itself not drawn: built of the kit's parts): the
/// name and the photo shown in the player's apps, edited by `ProfileController` and kept with the account.
struct PolkaProfileDialog: View {
    let text: UIText
    let close: () -> Void
    @StateObject private var profile: ProfileController
    @State private var picking = false
    @State private var picked: PhotosPickerItem?
    @FocusState private var focused: Bool

    init(account: Account, text: UIText, close: @escaping () -> Void) {
        self.text = text
        self.close = close
        let opened = account.profile
        _profile = StateObject(wrappedValue: ProfileController(profile: opened, keep: { name, photo in
            let words = PolkaAccountWords(text: text)
            // The API keeps the name and the photo whole, so they are read again first: another device may have changed the
            // one not touched here (E-account-11).
            if account.writes, await !account.refreshProfile() { return words.notSaved(.failed) }
            let edited = PlayerProfile(name: name, photo: photo).over(account.profile, since: opened)
            return await account.saveProfile(name: edited.name, photo: edited.photo).map { words.notSaved($0) }
        }))
    }

    var body: some View {
        PolkaDialog(title: text["polkaSettings.profile"], width: PolkaMeasure.dialogNarrowWidth, close: close) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaProfilePhoto(photo: profile.photo, name: profile.name)
                    Button(text["polkaSettings.profile.choose"]) { picking = true }
                        .buttonStyle(.polka(.normal, place: .panel))
                    if profile.photo != nil {
                        Button(text["polkaSettings.profile.remove"], action: profile.removePhoto)
                            .buttonStyle(.polka(.text, place: .panel))
                    }
                }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(text["polkaSettings.profile.name"]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink)
                        .accessibilityHidden(true)
                    TextField("", text: $profile.name)
                        .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        .textContentType(.name)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(save)
                        .accessibilityLabel(text["polkaSettings.profile.name"])
                        .padding(.horizontal, PolkaSpace.md)
                        .polkaField(focused: focused)
                }
                switch profile.message {
                case .photoUnreadable: PolkaProblemLine(line: text["polkaSettings.profile.photoUnreadable"])
                case .notSaved(let why): PolkaProblemLine(line: why)
                case nil: EmptyView()
                }
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(text["polkaSettings.profile.save"], action: save).buttonStyle(.polka(.main))
                    .disabled(profile.saving)
            }
        }
        .photosPicker(isPresented: $picking, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            // Taken off at once, so the same photo picked again is read again.
            picked = nil
            Task { await profile.choosePhoto { try? await item.loadTransferable(type: Data.self) } }
        }
    }

    private func save() {
        Task { if await profile.save() { close() } }
    }
}
