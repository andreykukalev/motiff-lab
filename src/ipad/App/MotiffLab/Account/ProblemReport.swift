import MessageUI
import SwiftUI
import UIKit

/// Where «Написать о проблеме» writes to: one address, set by the lead before a release (v1.17 plan item 3). Empty until
/// then, so no address is ever invented: the letter has no recipient and the sheet without Mail names none (E-report-3).
enum SupportContact {
    static let address = ""
}

/// «Написать о проблеме» (v1.17 plan item 3): a letter with a line for the player's words, then what the build is and on
/// what it runs: the version and its commit, iPadOS, the device's model and the interface's language. Nothing of the
/// player's pieces, files, account or analytics: only what is written here (E-report-1).
struct ProblemReport: Equatable, Sendable {
    let recipient: String?
    let subject: String
    let body: String

    /// The letter, in the interface's language, about this build on this iPad.
    @MainActor
    static func make(
        _ text: UIText, build: BuildInfo = .bundled, system: String = UIDevice.current.systemVersion, model: String = deviceModel(),
        address: String = SupportContact.address
    ) -> ProblemReport {
        var facts = ["\(text["about.version"]): \(build.version)"]
        if !build.commit.isEmpty { facts.append("\(text["about.commit"]): \(build.commit)") }
        facts += ["iPadOS \(system)", "\(text["report.device"]): \(model)", "\(text["report.language"]): \(text.language)"]
        let trimmed = address.trimmingCharacters(in: .whitespaces)
        return ProblemReport(
            recipient: trimmed.isEmpty ? nil : trimmed,
            subject: text.format("report.subject", build.version),
            body: "\(text["report.prompt"])\n\n\n\n—\n\(facts.joined(separator: "\n"))\n"
        )
    }

    /// The model's identifier, «iPad14,1», never the name the player gave the iPad; the simulated model in the simulator.
    static func deviceModel() -> String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}

/// The row in Settings · «О приложении»: «Написать о проблеме» and what the letter holds; Mail's letter when this iPad can
/// send mail, else the same words in a sheet to copy (E-report-2). Only here: nothing on the notes, so none in concert mode.
struct ProblemReportRow: View {
    let text: UIText
    @State private var mail = false
    @State private var copying = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Button(text["report.title"]) {
                if MFMailComposeViewController.canSendMail() { mail = true } else { copying = true }
            }
            .buttonStyle(DSButtonStyle(kind: .secondary))
            .accessibilityHint(text["report.hint"])
            .accessibilityIdentifier("ml-about-report")
            Text(text["report.hint"])
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
        .sheet(isPresented: $mail) {
            MailLetter(report: ProblemReport.make(text)).ignoresSafeArea()
        }
        .sheet(isPresented: $copying) {
            ProblemReportSheet(report: ProblemReport.make(text), text: text)
        }
    }
}

/// Mail's letter, written for the player to finish and send; it closes as they send, save or cancel it.
private struct MailLetter: UIViewControllerRepresentable {
    let report: ProblemReport
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(done: { dismiss() }) }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let letter = MFMailComposeViewController()
        letter.mailComposeDelegate = context.coordinator
        if let recipient = report.recipient { letter.setToRecipients([recipient]) }
        letter.setSubject(report.subject)
        letter.setMessageBody(report.body, isHTML: false)
        return letter
    }

    func updateUIViewController(_ letter: MFMailComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let done: () -> Void

        init(done: @escaping () -> Void) {
            self.done = done
        }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            done()
        }
    }
}

/// With no Mail account on this iPad: the address when there is one, the subject and the letter, selectable, and
/// «Скопировать», which puts the subject and the letter on the clipboard for any other way of sending them.
struct ProblemReportSheet: View {
    let report: ProblemReport
    let text: UIText
    @State private var copied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
                HStack(alignment: .top) {
                    Text(text["report.title"]).dsType(.title).foregroundStyle(Color.ds("ink")).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: CGFloat.ds("s-4"))
                    SheetCloseButton(text: text)
                }
                Text(text["report.noMail"])
                    .dsType(.body)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
                if let recipient = report.recipient {
                    line(text["report.to"], recipient)
                }
                line(text["report.subjectLabel"], report.subject)
                Text(report.body)
                    .dsType(.label)
                    .foregroundStyle(Color.ds("ink"))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CGFloat.ds("s-3"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
                Button(text[copied ? "report.copied" : "report.copy"]) {
                    UIPasteboard.general.string = Self.copied(report)
                    copied = true
                }
                .buttonStyle(DSButtonStyle(kind: .primary))
                .accessibilityIdentifier("ml-report-copy")
            }
            .padding(CGFloat.ds("s-6"))
            .fittedSheet()
        }
        .background(Color.ds("surface"))
    }

    /// What «Скопировать» puts on the clipboard: the address when there is one, the subject, then the letter.
    static func copied(_ report: ProblemReport) -> String {
        ([report.recipient, report.subject].compactMap { $0 } + ["", report.body]).joined(separator: "\n")
    }

    private func line(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            Text(value).dsType(.label).foregroundStyle(Color.ds("ink")).textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}
