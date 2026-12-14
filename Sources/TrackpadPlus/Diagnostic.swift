import AppKit

/// `TrackpadPlus --diagnostic` : vérifie chaque accès système, puis remet les réglages d'origine.
enum Diagnostic {
    static func run() {
        Trackpad.shared.start()
        print("Trackpads détectés :", Trackpad.shared.deviceCount)
        RunLoop.main.run(until: Date() + 5)
        print("Images reçues en 5 s :", Trackpad.shared.frameCount, "(0 si personne ne touche le trackpad)")
        Trackpad.shared.stop()

        check("Volume", Volume.level) { Volume.set($0) } read: { Volume.level }
        check("Luminosité", Brightness.level) { Brightness.set($0) } read: { Brightness.level }

        let muted = Volume.isMuted
        Volume.setMuted(!muted)
        usleep(150_000)
        print("Sourdine :", Volume.isMuted != muted ? "OK" : "ÉCHEC")
        Volume.setMuted(muted)
        print("Média en cours ou en pause :", Media.hasPlayer().map { $0 ? "oui" : "non" } ?? "ÉCHEC de la détection")
        print("Accessibilité :", AXIsProcessTrusted() ? "autorisée" : "non autorisée")
    }

    private static func check(_ name: String, _ original: Float?, set: (Float) -> Bool, read: () -> Float?) {
        guard let original else { return print(name, ": non réglable") }
        let target = original > 0.5 ? original - 0.1 : original + 0.1
        _ = set(target)
        usleep(300_000)
        let result = read() ?? -1
        _ = set(original)
        usleep(300_000)
        print(name, ":", abs(result - target) < 0.04 ? "OK" : "ÉCHEC",
              "(\(original) → \(result), remis à \(read() ?? -1))")
    }
}
