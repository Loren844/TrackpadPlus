import AppKit
import CryptoKit
import Security

/// Installe la dernière version publiée sur GitHub.
enum Updater {
    enum Outcome {
        case upToDate
        /// La nouvelle version est en place : il faut relancer l'app.
        case installed(String)
    }
    struct Failure: LocalizedError {
        var errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    static let page = URL(string: "https://github.com/Loren844/TrackpadPlus/releases/latest")!
    private static let feed = URL(string: "https://api.github.com/repos/Loren844/TrackpadPlus/releases/latest")!
    private static let downloads = "https://github.com/Loren844/TrackpadPlus/releases/download/"

    private struct Release: Decodable {
        struct Asset: Decodable {
            var name: String
            var browser_download_url: String
            var digest: String?
        }
        var tag_name: String
        var assets: [Asset]
    }

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static func update() async throws -> Outcome {
        var request = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (json, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure("GitHub ne répond pas.") }
        let release = try JSONDecoder().decode(Release.self, from: json)
        let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
        guard version.compare(currentVersion, options: .numeric) == .orderedDescending else { return .upToDate }

        guard let asset = release.assets.first(where: { $0.name == "TrackpadPlus.dmg" }),
              asset.browser_download_url.hasPrefix(downloads), let url = URL(string: asset.browser_download_url),
              let digest = asset.digest, digest.hasPrefix("sha256:") else { throw Failure("Installeur introuvable.") }

        let target = Bundle.main.bundleURL, files = FileManager.default
        guard target.pathExtension == "app", !target.path.contains("/AppTranslocation/"),
              files.isWritableFile(atPath: target.deletingLastPathComponent().path) else {
            throw Failure("Glisse d'abord TrackpadPlus dans le dossier Applications.")
        }

        let (dmg, _) = try await URLSession.shared.download(from: url)
        defer { try? files.removeItem(at: dmg) }
        let hash = SHA256.hash(data: try Data(contentsOf: dmg)).map { String(format: "%02x", $0) }.joined()
        guard digest == "sha256:" + hash else { throw Failure("Le fichier téléchargé est abîmé.") }

        // Même disque que l'app, pour que le remplacement final soit instantané.
        let work = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: target, create: true)
        defer { try? files.removeItem(at: work) }
        let mount = work.appendingPathComponent("dmg"), new = work.appendingPathComponent("TrackpadPlus.app")
        try files.createDirectory(at: mount, withIntermediateDirectories: false)
        guard Shell.run("/usr/bin/hdiutil", ["attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path, dmg.path],
                        timeout: 60) != nil else { throw Failure("Impossible d'ouvrir l'installeur.") }
        let copied = Result { try files.copyItem(at: mount.appendingPathComponent("TrackpadPlus.app"), to: new) }
        _ = Shell.run("/usr/bin/hdiutil", ["detach", "-force", mount.path], timeout: 30)
        try copied.get()

        try verify(new, version: version)
        _ = try files.replaceItemAt(target, withItemAt: new)
        return .installed(version)
    }

    /// La version doit être celle annoncée, sinon l'app se mettrait à jour en boucle.
    private static func verify(_ app: URL, version: String) throws {
        let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        var code: SecStaticCode?
        guard info?["CFBundleIdentifier"] as? String == "local.trackpadplus",
              info?["CFBundleShortVersionString"] as? String == version,
              SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate), nil) == errSecSuccess
        else { throw Failure("La nouvelle version n'est pas valide.") }
    }

    /// Rouvre l'app dès que ce processus est terminé. À appeler juste avant de quitter.
    static func relaunchAfterExit() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", #"while kill -0 "$1" 2>/dev/null; do sleep 0.2; done; exec open -n "$2""#, "sh",
                             String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        try? process.run()
    }
}
