#if os(macOS)
import Foundation
import Releases

/// The app the installer is in, as the installer finds it itself: nothing
/// of it is what the app says.
public enum Installed {
    /// The app an installer's bundle is in: the bundle is in its
    /// `Contents/XPCServices`.
    public static func app(ofInstaller bundle: URL) -> URL {
        bundle.standardizedFileURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// The version of an app whole, as a release's bundle says it under
    /// the key `EcranVersion`; the version of no release where it says
    /// none, as an app built from the repository does.
    public static func version(of app: URL) -> ReleaseVersion {
        guard let data = try? Data(contentsOf: app.appendingPathComponent("Contents/Info.plist", isDirectory: false)),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let written = plist[key] as? String, let version = ReleaseVersion(written) else { return .none }
        return version
    }

    /// The key of a bundle that says its version whole: the system's own
    /// two say three numbers, so two betas say the same there.
    public static let key = "EcranVersion"
}

extension Install.Spot {
    /// The app's place as the system says it is now.
    public static func read(app: URL) -> Install.Spot {
        let files = FileManager.default
        let folder = app.deletingLastPathComponent()
        let onlyRead = (try? app.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? true
        return Install.Spot(
            app: app.path,
            canBeChanged: files.isWritableFile(atPath: folder.path) && files.isWritableFile(atPath: app.path),
            onADiskThatIsOnlyRead: onlyRead
        )
    }
}
#endif
