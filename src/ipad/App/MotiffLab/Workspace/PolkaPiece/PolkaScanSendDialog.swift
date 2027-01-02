import SwiftUI

/// «Распознать ноты со скана» (canvas B-77): what will leave the iPad, what will happen to it and to the piece, shown before every sending;
/// nothing is sent until «Отправить 5 страниц». The canvas's «Что вы знаете о пьесе» is not here: nothing takes the metre or the key as given yet.
struct PolkaScanSendDialog: View {
    let reading: PdfNotesReading
    /// What the check says of the PDF: which pages go.
    let check: PdfCheck
    /// The source as the piece's list names it.
    let name: String
    let photos: Bool
    let text: UIText
    /// The pages are on their way.
    let sent: () -> Void
    let close: () -> Void
    @State private var bytes: Int?
    @State private var minutes: Int?
    @EnvironmentObject private var account: Account

    private var pages: [Int] { check.forServer }

    var body: some View {
        PolkaDialog(title: text[photos ? "polkaPdf.scan.title.photos" : "polkaPdf.scan.title"], width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                PolkaPanelHeading(title: text[photos ? "polkaPiece.source.photos" : "polkaPdf.scan.source"])
                source
                PolkaPanelHeading(title: text["polkaPdf.scan.what"])
                said(minutes.map { text.count("polkaPdf.scan.minutes", $0) + " " + text["polkaPdf.scan.play"] } ?? text["polkaPdf.scan.play"])
                said(text[photos ? "polkaPdf.scan.beside.photos" : "polkaPdf.scan.beside"])
                if !check.read.isEmpty {
                    said(text.format("polkaPdf.scan.whole", PolkaPdfNotesWords.named(pages, text)))
                }
                PolkaServerBlocked(words: PolkaScanWords.blocker(account, text), text: text)
            }
            .foregroundStyle(PolkaColor.ink)
        } footer: {
            PolkaDialogButtons(note: text["polkaPdf.scan.sent"]) {
                Button(text["polkaPdf.scan.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(text.count("polkaPdf.scan.send", pages.count), action: send).buttonStyle(.polka(.main))
                    .polkaUnavailable(waits)
                    .accessibilityIdentifier("ml-scan-send")
            }
        }
        .task {
            bytes = await reading.document()?.data.count
            // Only its `/health` is asked, which wakes a server asleep; nothing of the musician's goes.
            guard waits == nil, let address, case .success(let health) = await ScanServer.health(address, session: account.session) else { return }
            minutes = health.minutes(pages: pages.count)
        }
    }

    private var address: URL? { ScanServer.shared.address(hosted: ScanServer.hosted(account)) }

    private var source: some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaIcon(photos ? .camera : .pdf, size: PolkaMeasure.iconMedium).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                Text(name).polkaText(PolkaType.label).lineLimit(2)
                Text(size).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .padding(PolkaSpace.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PolkaColor.track, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .accessibilityElement(children: .combine)
    }

    /// «5 страниц · 4,8 МБ»: the pages with music, and the file.
    private var size: String {
        let counted = text.count(photos ? "polkaPiece.source.shots" : "polkaPiece.source.pages", check.pages)
        guard let bytes else { return counted }
        return counted + " · " + Int64(bytes).formatted(.byteCount(style: .file).locale(Locale(identifier: text.language)))
    }

    private func said(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).fixedSize(horizontal: false, vertical: true)
    }

    /// Why nothing can be sent now.
    private var waits: String? {
        if let blocked = PolkaScanWords.blocker(account, text) { return blocked }
        return bytes.map { $0 > ScanServer.maxUploadBytes } == true ? ScanProblem.tooLarge.text(text) : nil
    }

    private func send() {
        guard let address else { return }
        reading.send(to: ScanTarget(address: address, account: account))
        sent()
    }
}

/// The pages with the scan server, in the panel «Распознавание» (canvas B-78): how many are read and how long is left, each page and where it
/// is, and «Остановить». The canvas's «Пауза» is not here: a page the server has begun it reads to its end.
struct PolkaScanProgress: View {
    let sent: ScanJobStatus
    let text: UIText
    /// Nil once every page is read.
    let stop: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(text["polkaPdf.scan.going"]).polkaText(PolkaType.cardTitle).accessibilityAddTraits(.isHeader)
                Text(PolkaScanWords.progress(sent, text)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                bar
            }
            .padding(PolkaSpace.md)
            ForEach(sent.pages, id: \.page) { page in
                PolkaRule(colour: PolkaColor.line)
                row(page)
            }
        }
        .polkaRaised()
        Text(text["polkaPdf.scan.leave"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
        if let stop {
            Button(action: stop) { Text(text["polkaPdf.notes.stop"]).frame(maxWidth: .infinity) }
                .buttonStyle(.polka(.normal, place: .panel))
                .accessibilityIdentifier("ml-notes-stop")
        }
    }

    private var bar: some View {
        let progress = sent.progress
        return Capsule().fill(PolkaColor.line).frame(height: PolkaBarMeasure.sourceDoneHeight)
            .overlay {
                GeometryReader { room in
                    Capsule().fill(PolkaColor.app).frame(width: room.size.width * Double(progress.done) / Double(progress.pages))
                }
            }
            .accessibilityHidden(true)
    }

    private func row(_ page: ScanJobStatus.Page) -> some View {
        let (state, words) = PolkaScanWords.state(of: page, text)
        return HStack(spacing: PolkaSpace.md) {
            Text(text.format("polkaPdf.scan.page", String(page.page))).polkaText(PolkaType.label).monospacedDigit()
            if let sign = Self.sign(state) { PolkaIcon(sign, size: PolkaMeasure.iconSmall).foregroundStyle(Self.ink(state)).accessibilityHidden(true) }
            Text(words).polkaText(PolkaType.caption).foregroundStyle(Self.ink(state))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, PolkaSpace.md)
        .frame(minHeight: PolkaSize.touchMin)
        .accessibilityElement(children: .combine)
    }

    private static func sign(_ state: PolkaScanWords.PageState) -> PolkaIconName? {
        switch state {
        case .waiting: nil
        case .reading: .clock
        case .read: .check
        case .unread: .info
        }
    }

    private static func ink(_ state: PolkaScanWords.PageState) -> Color {
        switch state {
        case .waiting: PolkaColor.textMuted
        case .reading: PolkaColor.app
        case .read: PolkaColor.ok
        case .unread: PolkaColor.danger
        }
    }
}
