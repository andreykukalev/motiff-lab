import SwiftUI

/// Settings' scan server, in a build without Motiff Lab's server (the web app's AccountPanel `#scan`): the address of the
/// player's own server, saved and checked, or scanning turned off.
struct ScanPanel: View {
    @ObservedObject var scan: ScanServer
    let text: UIText
    @State private var address = ""
    @State private var status: String?

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text["settings.scanTitle"]).dsType(.label).foregroundStyle(Color.ds("ink"))
            Text(text["settings.scanWhat"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            TextField(ScanServer.suggested, text: $address)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { Task { await save() } }
                .dsType(.body)
                .foregroundStyle(Color.ds("ink"))
                .padding(.horizontal, CGFloat.ds("s-3"))
                .frame(height: CGFloat.ds("h-control"))
                .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
                .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-s")).strokeBorder(Color.ds("hairline-strong")))
                .accessibilityLabel(text["settings.scanAddress"])
            HStack(spacing: CGFloat.ds("s-2")) {
                Button(text["settings.scanSave"]) { Task { await save() } }
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                if current != nil {
                    Button(text["settings.scanTurnOff"]) {
                        scan.choose(nil)
                        status = nil
                    }
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                }
            }
            Text(status ?? current.map { text.format("settings.scanStatusUses", $0.absoluteString) } ?? text["settings.scanStatusOff"])
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
                .accessibilityAddTraits(.updatesFrequently)
            if let current, !ScanServer.isLocal(current) {
                Text(text["settings.scanElsewhere"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
        }
        .onAppear { address = current?.absoluteString ?? "" }
    }

    private var current: URL? { scan.address(hosted: nil) }

    private func save() async {
        guard let parsed = ScanServer.parse(address) else {
            status = text["settings.scanBadAddress"]
            return
        }
        scan.choose(parsed)
        status = text["settings.scanChecking"]
        switch await ScanServer.check(parsed) {
        case .success(let engine): status = text.format("settings.scanConnected", engine)
        case .failure(let problem): status = text.format("settings.scanSavedBut", problem.text(text))
        }
    }
}

/// Read the notes from a PDF piece (0011, 0023; the web app's RecognisePanel): the PDF goes to the scan server, and the
/// notes it reads become a separate piece; the PDF piece stays as it is (Andrei, 2026-11-05). What leaves the device is one
/// line naming the server set in Settings, and Recognise notes sends it: pressing the button is the player's yes, with no
/// switch to turn on each time (issue #479 item 17). While it is read, a segment a page says which pages are read and
/// which is being read, and, once a page is timed, about how long is left (v0.5.6, #533 section 1); its sheet is as tall
/// as it is (`fittedSheet`). On Motiff Lab's server it needs an account and Pro, offered here.
struct ReadNotesPanel: View {
    let address: URL?
    let hosted: Bool
    let signedIn: Bool
    let pro: Bool
    let text: UIText
    /// The panel's heading; Read the notes unless given.
    var heading: String? = nil
    /// What becomes of the notes read, under Send; that they go into this piece unless given.
    var keeps: String? = nil
    /// The key of the line on what is sent and to where ({0} the address), in place of the PDF's.
    var line: String? = nil
    let settings: () -> Void
    /// Sends the PDF and puts the notes into the piece, or adds them as a version; answers why not, or nil once done.
    let read: () async -> String?
    /// The PDF to be sent: with scan jobs on (decision record 0035 section 6), the panel says before sending which pages the
    /// iPad read itself, which go to the server and about how long they take (`ScanServer.jobPlanLine`).
    var pdf: Data? = nil
    /// The title of the piece being recognised now (`RecognitionQueue.busy`): one recognition at a time (Andrei,
    /// 2026-11-25), so the panel says so in place of Send.
    var busy: String? = nil
    /// «Войдите снова» with «Войти» while the account's sign-in has expired (v1.8 с-1, the account's `SignInAgainLine`),
    /// shown for Motiff Lab's server.
    var signInAgain: AnyView? = nil
    @State private var reading = false
    @State private var problem: String?
    @State private var planned: String?
    @StateObject private var feed = ScanFeed()

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(heading ?? text["pdf.readNotes"]).overline().accessibilityAddTraits(.isHeader)
            if let busy, !reading {
                caption(text.format("recognition.busy", busy))
            } else if let address {
                if hosted && !signedIn {
                    caption(text["scan.signInPrompt"])
                    Button(text["settings.signIn"], action: settings).buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                } else if hosted && !pro {
                    HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                        Tag(text: "Pro", kind: .saved)
                        caption(text["scan.proPrompt"])
                    }
                } else {
                    if hosted, let signInAgain { signInAgain }
                    caption(line.map { text.format($0, address.absoluteString) } ?? sentTo(address))
                    if let planned { caption(planned) }
                    Button {
                        Task { await send() }
                    } label: {
                        Text(reading ? text["import.scanBusy"] : text["pdf.readSend"])
                    }
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                    .disabled(reading)
                    if reading, let progress = feed.progress {
                        ScanProgressBar(progress: progress, text: text)
                    }
                    caption(keeps ?? text["pdf.readKeeps"])
                }
            } else {
                caption(text["import.scanSetUp"])
                Button(text["import.scanSetUpLink"], action: settings).buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
            }
            // An expired sign-in is said by its line, with «Войти», and no longer once the player signed in again.
            if let problem, problem != text["account.signInAgain"] {
                Text(problem).dsType(.caption).foregroundStyle(Color.ds("danger")).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CGFloat.ds("s-4"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface"))
        .task { if ScanServer.jobs { planned = await ScanServer.jobPlanLine(data: pdf, address: address, text: text) } }
    }

    private func caption(_ words: String) -> some View {
        Text(words).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
    }

    /// Where Recognise notes sends the PDF: Motiff Lab's server, or the address set in Settings; as a scan job, kept there
    /// until the iPad has fetched what was read, at most 24 hours (decision record 0035 section 4).
    private func sentTo(_ address: URL) -> String {
        let job = ScanServer.jobs
        if hosted { return text[job ? "pdf.readLineHostedJob" : "pdf.readLineHosted"] }
        let here = ScanServer.isLocal(address)
        return text.format(here ? (job ? "pdf.readLineHereJob" : "pdf.readLineHere") : (job ? "pdf.readLineJob" : "pdf.readLine"), address.absoluteString)
    }

    /// Sends the PDF on the player's press, with the pages as they go to the bar.
    @MainActor
    private func send() async {
        reading = true
        problem = nil
        let feed = feed
        problem = await ScanProgress.$listener.withValue({ feed.progress = $0 }) {
            await read()
        }
        feed.progress = nil
        reading = false
    }
}
