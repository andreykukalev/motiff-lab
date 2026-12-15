import Foundation

/// The two server environments a build knows (infra/README.md, "The develop environment"; Andrei, 2026-11-12): Main, the
/// players' API, scan server and real database, and Test, develop's own servers with a test database. Both sign in to the
/// same tenant with the same registrations, so the sign-in stays when the iPad switches. A tool for testing, not a
/// feature: only a version build or a tester sees the switch (`EnvironmentSetup.offersChoice`).
enum ServerEnvironment: String, CaseIterable, Sendable {
    case main
    case test

    /// Where the environment's project files are. Main's are in Documents itself, where every piece was before there were
    /// two environments, so the pieces already on an iPad (synced with Main until version 0.3) stay Main's and never reach
    /// the test database; Test's are in Documents/Test, a folder of their own that Main's library never reads.
    func projectsFolder(in documents: URL) -> URL {
        self == .main ? documents : documents.appendingPathComponent("Test", isDirectory: true)
    }

    /// What the iPad knows of the environment's online copies (`SyncRecords`): Main's in sync.json, as before; Test's in
    /// sync-test.json, so an ETag of one database is never sent to the other.
    func syncRecords(in support: URL) -> URL {
        support.appendingPathComponent(self == .main ? "sync.json" : "sync-test.json")
    }

    /// The environment's project files in this app's Documents, the folder made when first needed.
    var projectsFolder: URL {
        let folder = projectsFolder(in: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0])
        if self != .main { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        return folder
    }

    /// The environment's sync records in this app's Application Support.
    var syncRecordsURL: URL {
        syncRecords(in: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0])
    }
}

/// The environments of a build and its rules, read from `Account.json`: Main's servers are the "Account" block's own
/// (the published web app's values), Test's are under "Environments", and "Default" is where the build starts: "main"
/// in the committed file and for a build of a commit in main, "test" for a version build (`src/ipad/build-version.sh`).
struct EnvironmentSetup: Equatable, Sendable {
    let main: AccountOptions
    /// Main's sign-in with Test's servers; nil in a build that knows only Main.
    let test: AccountOptions?
    let buildDefault: ServerEnvironment

    init(main: AccountOptions, test: AccountOptions?, buildDefault: ServerEnvironment) {
        self.main = main
        self.test = test
        // A build that knows no Test server can only start in Main.
        self.buildDefault = test == nil ? .main : buildDefault
    }

    /// A version build (a commit not in main yet) starts in Test; a build from main starts in Main.
    var isVersionBuild: Bool { buildDefault == .test }

    func options(_ environment: ServerEnvironment) -> AccountOptions {
        environment == .test ? (test ?? main) : main
    }

    /// Where the environment chosen in Settings is kept: one choice for version builds and one for builds from main, so a
    /// build from main installed after a version starts in Main again unless the switch was used in a build from main.
    var choiceKey: String { "ml-environment." + buildDefault.rawValue }

    /// The environment the iPad works in: the one chosen in Settings, else the build's default.
    func current(chosen: String?) -> ServerEnvironment {
        guard test != nil, let chosen, let environment = ServerEnvironment(rawValue: chosen) else { return buildDefault }
        return environment
    }

    /// Whether Settings shows the environment row: in a version build, for a tester, and whenever the iPad is not in the
    /// build's default, so it can always go back. A player of a build from main never sees it.
    func offersChoice(current: ServerEnvironment, isTester: Bool) -> Bool {
        test != nil && (isVersionBuild || isTester || current != buildDefault)
    }

    /// Whether the iPad may change anything online in the environment: Test always; Main always in a build from main,
    /// and in a version build only when the player allowed it for this build (read only by default).
    func writes(_ environment: ServerEnvironment, mainAllowed: Bool) -> Bool {
        environment == .test || !isVersionBuild || mainAllowed
    }

    /// Where "Allow writing to Main" is kept: the build it was allowed for, so every newly installed build starts read only.
    static let mainWritesKey = "ml-environment.main-writes"

    /// This build, "0.3 (412)": its version and build number (`src/ipad/build-version.sh` sets both from the tag).
    static func build(bundle: Bundle = .main) -> String {
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let number = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return "\(version) (\(number))"
    }

    /// Whether writing to Main was allowed for this build.
    static func mainWritesAllowed(_ defaults: UserDefaults, for current: String = EnvironmentSetup.build()) -> Bool {
        defaults.string(forKey: mainWritesKey) == current
    }

    private struct File: Decodable {
        let account: AccountOptions
        let environments: Environments?

        struct Environments: Decodable {
            let buildDefault: String?
            let test: Servers?
            enum CodingKeys: String, CodingKey { case buildDefault = "Default", test = "Test" }
        }

        struct Servers: Decodable {
            let api: String
            let scan: String
            enum CodingKeys: String, CodingKey { case api = "Api", scan = "Scan" }
        }

        enum CodingKeys: String, CodingKey { case account = "Account", environments = "Environments" }
    }

    /// The setup in an Account.json's bytes; nil when Main's sign-in is not complete (a build without sign-in).
    static func read(_ data: Data) -> EnvironmentSetup? {
        guard let file = try? JSONDecoder().decode(File.self, from: data), file.account.isConfigured else { return nil }
        var test: AccountOptions?
        if let servers = file.environments?.test, URL(string: servers.api)?.host != nil {
            var options = file.account
            options.api = servers.api
            options.scan = servers.scan
            test = options
        }
        let chosen = file.environments?.buildDefault.flatMap(ServerEnvironment.init(rawValue:)) ?? .main
        return EnvironmentSetup(main: file.account, test: test, buildDefault: chosen)
    }

    static func load(bundle: Bundle = .main) -> EnvironmentSetup? {
        guard let url = bundle.url(forResource: "Account", withExtension: "json"), let data = try? Data(contentsOf: url) else { return nil }
        return read(data)
    }

    /// The app's own setup, read once.
    static let bundled: EnvironmentSetup? = load()

    /// The environment this app works in now, read from the preferences each time, so the project files and the sync
    /// follow a switch at once (`ProjectFiles.folder`, `SyncRecords.url`).
    static func current(_ defaults: UserDefaults = .standard) -> ServerEnvironment {
        guard let bundled else { return .main }
        return bundled.current(chosen: defaults.string(forKey: bundled.choiceKey))
    }
}
