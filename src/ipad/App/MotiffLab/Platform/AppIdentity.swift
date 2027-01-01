import Foundation

/// The app's name and the extension of the files it gives away, both working ones (Andrei, 1 January 2027): they are written once, in
/// Config/Base.xcconfig, from where the home screen, the system's permission questions and these read them. A text says the name as
/// `{app}` (UIText). What is kept on the iPad has its own suffix, which a new name never changes (`ProjectFiles.suffix`).
enum AppIdentity {
    static let name = value("CFBundleDisplayName")
    /// Without its dot: «motiff».
    static let fileExtension = value("MotiffFileExtension")

    private static func value(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
}
