import SwiftUI

/// The Settings sheet (0018 section 10, the web app's SettingsSheet): the sections on the left, the three presets first,
/// then a switch for each element they set; the piece's own choices listed, to clear in one tap. Only the settings the
/// iPad acts on are shown: the others join the sheet with the features they switch. It shows the device's settings
/// (`DeviceSettings`) with the account's panels (Account), the scan server's (Import) and the kinds of extra
/// information (Marks), as the screens compose the features, so it is Workspace's (W2.12, v1.6 i-14).
/// Seven sections since v1.12 (plan item 7, E-settings-6): a section that held a row or two joined the nearest, the
/// presets first in «Ноты» (as the kit's Guidance had them first), «Моя рука» and «Моя гитара» in «Инструмент»; a
/// section's page does not repeat its name, which its chosen tab already shows. Recognition is one line in «Аккаунт» since
/// v1.13 (plan item 4): the scan server's address and the engine are «О приложении»'s «Для проверки» (`TestingSection`).
struct SettingsSheet: View {
    enum SheetSection: String, CaseIterable, Hashable {
        case score, layers, roll, instrument, appearance, account, about
    }

    @ObservedObject var settings: DeviceSettings
    @ObservedObject var account: Account
    let text: UIText
    /// The open piece's own choices, by id; empty outside a piece.
    var pieceOverrides: [String: String] = [:]
    var clearPiece: (() -> Void)?
    /// "‹ More" when opened from More: puts the sheet away and opens More again (testing item 20); nil from elsewhere.
    var back: (label: String, action: () -> Void)?
    @State var section = SheetSection.score
    /// «Для проверки» shown in «О приложении», where the scan server is set up (the PDF's «Настройте его в Настройках»).
    var showTesting = false
    @ObservedObject private var scan = ScanServer.shared
    /// «Моя рука» (v1.10), this iPad's (`HandSize`): the piece's fingering suggestion is worked out for it.
    @AppStorage(HandSize.key) private var hand = HandSize.medium.rawValue
    @Environment(\.dismiss) private var dismiss

    private static let presets = ["learning", "practising", "clean"]
    private static let layers = ["ink", "notes", "bookmarks", "analysis"]

    var body: some View {
        GeometryReader { size in
            // Landscape: the sections on the left, as in the kit (screen 32); portrait: tabs along the top.
            if size.size.width > size.size.height, size.size.width > 600 {
                HStack(alignment: .top, spacing: 0) {
                    navigation(vertical: true)
                        .frame(width: 200)
                        .padding(CGFloat.ds("s-4"))
                        .frame(maxHeight: .infinity, alignment: .top)
                        .background(Color.ds("surface-2"))
                    pane
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        navigation(vertical: false).padding(CGFloat.ds("s-3"))
                    }
                    .background(Color.ds("surface-2"))
                    pane
                }
            }
        }
        .background(Color.ds("surface"))
        .modifier(PageSizedSheet())
        .task { await settings.load() }
        // The API scales to zero: a plan or profile that did not come at launch is asked again when Settings opens.
        .task { await account.refreshIfMissing() }
    }

    @ViewBuilder private func navigation(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        layout {
            if vertical {
                Text(text["settings.title"])
                    .dsType(.heading)
                    .foregroundStyle(Color.ds("ink"))
                    .padding(.bottom, CGFloat.ds("s-3"))
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(SheetSection.allCases, id: \.self) { item in
                let on = item == section
                Button {
                    section = item
                } label: {
                    SteadyWord(text: name(item), on: on, size: 15, relativeTo: .body, alignment: .leading)
                        .foregroundStyle(on ? Color.ds("accent") : Color.ds("ink"))
                        .padding(.horizontal, CGFloat.ds("s-3"))
                        .frame(minHeight: CGFloat.ds("h-control"))
                        .frame(maxWidth: vertical ? .infinity : nil, alignment: .leading)
                        .background(on ? Color.ds("accent-tint") : .clear, in: RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("ml-settings-\(item.rawValue)")
            }
        }
    }

    private var pane: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if let back {
                    BackChip(label: back.label, text: text, action: back.action)
                        .padding(.leading, -CGFloat.ds("s-2"))
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Icon(name: "close").frame(width: 32, height: 32)
                }
                .buttonStyle(BarActionStyle())
                .accessibilityLabel(text["settings.close"])
            }
            .padding(.horizontal, CGFloat.ds("s-6"))
            .padding(.top, CGFloat.ds("s-4"))
            ScrollView {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-5")) {
                    rows
                }
                .padding(.horizontal, CGFloat.ds("s-6"))
                .padding(.vertical, CGFloat.ds("s-4"))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !pieceOverrides.isEmpty, let clearPiece {
                // The piece's own choices, made from the score: listed here and cleared in one tap.
                VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                    Text(text.format("settings.thisPiece", pieceOverrides.keys.sorted().map { overrideName($0, pieceOverrides[$0] ?? "") }.joined(separator: ", ")))
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("ink-2"))
                    Button(text["settings.clearPiece"], action: clearPiece)
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
                .padding(.horizontal, CGFloat.ds("s-6"))
                .padding(.vertical, CGFloat.ds("s-3"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(Color.ds("hairline")).frame(height: 1) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-settings-pane")
    }

    @ViewBuilder private var rows: some View {
        switch section {
        case .score:
            presetChoice
            switchRow("playback.follow", text["settings.follow"], hint: text["settings.followHint"])
            switchRow("score.evenBars", text["settings.evenBars"], hint: text["settings.evenBarsHint"])
        case .layers:
            Text(text["settings.layersHow"])
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
            ForEach(Self.layers, id: \.self) { layer in
                switchRow("layers.\(layer)", text["layers.\(layer)"])
            }
            // Extra information (testing item 33): off by default, each kind with its own switch.
            switchRow("layers.extra", text["extra.title"])
            ForEach(MarksModel.extra, id: \.self) { item in
                switchRow("layers.\(item)", text["extra.\(item)"])
            }
        case .roll:
            switchRow("roll.noteNames", text["roll.noteNames"])
            choiceRow("notes.naming", text["settings.noteNaming"]) { text["settings.noteNaming.\($0)"] }
            choiceRow("roll.colour", text["roll.colourBy"]) { text["settings.rollColour.\($0)"] }
        case .instrument:
            instrument
        case .appearance:
            choiceRow("appearance.theme", text["settings.theme"], hint: text["settings.themeHint"]) { text["settings.theme.\($0)"] }
            // Русский or English, picked here (Andrei, 2026-11-15); until then the iPad's. The screens are built again in it.
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                Text(text["settings.language"]).dsType(.label).foregroundStyle(Color.ds("ink"))
                SegmentedChoice(options: UIText.languages.map { ($0, text["settings.language.\($0)"]) }, chosen: text.language, label: text["settings.language"]) { picked in
                    Task { await InterfaceLanguage.shared.choose(picked) }
                }
                Text(text["settings.languagePadHint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
        case .account:
            AccountPanel(account: account, text: text)
            // Main or Test (Andrei, 2026-11-12): only in a version build or for a tester.
            EnvironmentPanel(account: account, text: text)
            recognition
        case .about:
            // Which build this is and where it works (Andrei, 2026-11-13); in Test, clearing the test library; «Для проверки»
            // (v1.13); what the app and its scan server use, under which licences (in More until v1.12).
            AboutPanel(account: account, text: text, showTesting: showTesting) {
                if ScanServer.hosted(account) == nil || scan.chosen != nil {
                    // Without Motiff Lab's server, the player's own scan server (0011), as in the web app's Settings; also where
                    // the player's own choice stands, so «Распознавание» never points here to nothing (E-settings-11).
                    ScanPanel(scan: scan, text: text)
                }
                // The engine that reads scans (v0.5.7; a setting since v0.6.5): «Четыре движка» in the background (version 1.3,
                // the default since the 1.3 hotfix), «Авто» (0029), which reads a notation program's pages on the iPad, or homr
                // or copisteria on the scan server.
                choiceRow(ScanServer.engineChoice, text["settings.scanEngineChoice"], hint: text["settings.scanEngineHint"]) { engineName($0) }
            }
        }
    }

    /// «Распознавание» (v1.13 plan item 4): where scans go, in one line; where the address is set only for a player who set
    /// one or has none, as Motiff Lab's server needs none.
    private var recognition: some View {
        let hosted = ScanServer.hosted(account)
        let line = Self.recognitionLine(address: scan.address(hosted: hosted), hosted: hosted, text: text)
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            fact(text["settings.recognition"], line.value)
            if line.pointsToTesting {
                Text(text["scan.whereAddress"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The words of «Распознавание»: Motiff Lab's scan server (docs/glossary.md: never the bare «сервер Motiff Lab»), the
    /// player's own with its host, or off where scans go nowhere (scanning turned off, or a build without Motiff Lab's
    /// server and no address yet); and whether to say where the address is set.
    static func recognitionLine(address: URL?, hosted: URL?, text: UIText) -> (value: String, pointsToTesting: Bool) {
        guard let address else { return (text["settings.recognition.off"], true) }
        if address == hosted { return (text["settings.recognition.hosted"], false) }
        let host = [address.host ?? address.absoluteString, address.port.map { String($0) }].compactMap { $0 }.joined(separator: ":")
        return (text.format("settings.recognition.own", host), true)
    }

    /// «Набор настроек»: the three presets first (0018 section 10, the kit's Guidance first), and what the one chosen does.
    private var presetChoice: some View {
        choiceRow(text["settings.presetLabel"], options: Self.presets, chosen: settings.preset, hint: text["settings.presetHint.\(settings.preset)"],
                  name: { text["settings.preset.\($0)"] }) { settings.apply(preset: $0) }
    }

    /// «Инструмент»: the hand the fingering is worked out for and the guitar the versions are made for.
    @ViewBuilder private var instrument: some View {
        // «Моя рука» (the fingering spec, item 7): the stretches a suggestion allows; «Средняя» until chosen.
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            Text(text["settings.section.hand"]).overline().accessibilityAddTraits(.isHeader)
            ForEach(HandSize.allCases, id: \.self) { size in
                Button(text["settings.hand.\(size.rawValue)"]) { hand = size.rawValue }
                    .buttonStyle(DSItemStyle(on: HandSize(rawValue: hand) ?? .medium == size, outline: .rounded))
                    .accessibilityAddTraits(HandSize(rawValue: hand) ?? .medium == size ? .isSelected : [])
            }
            Text(text["settings.hand.hint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
        }
        // «Моя гитара» (UX «Гитара в приложении», «Настройки»; v1.9 и-4): the guitar the versions are made and sound for.
        // One today, steel strings in standard tuning (Andrei, 2026-12-02): shown, not chosen; other tunings come later.
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text["settings.section.guitar"]).overline().accessibilityAddTraits(.isHeader)
            fact(text["settings.guitar.kind"], text["settings.guitar.steel"])
            fact(text["settings.guitar.tuning"], text["settings.guitar.standard"])
            Text(text["settings.guitar.hint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A setting shown and not chosen: its name and its value.
    private func fact(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-3")) {
            Text(label).dsType(.label).foregroundStyle(Color.ds("ink"))
            Spacer(minLength: CGFloat.ds("s-2"))
            Text(value).dsType(.label).foregroundStyle(Color.ds("ink-2")).multilineTextAlignment(.trailing)
        }
        .frame(minHeight: CGFloat.ds("h-control"))
        .accessibilityElement(children: .combine)
    }

    private func switchRow(_ id: String, _ label: String, on: String = "on", off: String = "off", hint: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            Toggle(label, isOn: Binding(get: { settings[id] == on }, set: { settings.set(id, $0 ? on : off) }))
                .dsType(.label)
                .foregroundStyle(Color.ds("ink"))
                .tint(Color.ds("accent"))
            if let hint {
                Text(hint).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
        }
    }

    /// A setting of the catalogue chosen among its few choices, in one row.
    private func choiceRow(_ id: String, _ label: String, hint: String? = nil, name: @escaping (String) -> String) -> some View {
        choiceRow(label, options: settings.catalogue[id]?.choices ?? [], chosen: settings[id], hint: hint, name: name) { settings.set(id, $0) }
    }

    /// A choice among a few, in one row: its name, the options by their words, and what a choice does; a hint under it.
    private func choiceRow(_ label: String, options: [String], chosen: String, hint: String?, name: @escaping (String) -> String,
                           choose: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(label).dsType(.label).foregroundStyle(Color.ds("ink"))
            SegmentedChoice(options: options.map { ($0, name($0)) }, chosen: chosen, label: label, choose: choose)
            if let hint {
                Text(hint).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
        }
    }

    /// A choice of «Движок» as the player reads it: Motiff Lab's own two by their words, an engine by its name.
    private func engineName(_ choice: String) -> String {
        switch choice {
        case ScanServer.allEngines: text["settings.scanEngineAll"]
        case ScanServer.auto: text["settings.scanEngineAuto"]
        default: choice
        }
    }

    private func name(_ section: SheetSection) -> String {
        switch section {
        case .score: text["settings.section.score"]
        case .layers: text["settings.section.layers"]
        case .roll: text["settings.section.roll"]
        case .instrument: text["settings.section.instrument"]
        case .appearance: text["settings.appearance"]
        case .account: text["settings.section.account"]
        case .about: text["settings.section.about"]
        }
    }

    /// "Bookmarks: hidden".
    private func overrideName(_ id: String, _ value: String) -> String {
        if id.hasPrefix("layers.") {
            let layer = String(id.dropFirst("layers.".count))
            let name = layer == "extra" ? text["extra.title"] : MarksModel.extra.contains(layer) ? text["extra.\(layer)"] : text[id]
            return "\(name): \(text[value == "off" ? "settings.hidden" : "settings.shown"])"
        }
        return id
    }
}

/// A sheet the size of a page on iPadOS 18 and later, wide enough in landscape for the sections on the left; the
/// system's form sheet before.
private struct PageSizedSheet: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.presentationSizing(.page)
        } else {
            content
        }
    }
}
