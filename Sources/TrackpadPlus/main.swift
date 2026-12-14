import AppKit

if CommandLine.arguments.contains("--diagnostic") {
    Diagnostic.run()
    exit(0)
}

if CommandLine.arguments.contains("--update") {
    Task {
        do {
            switch try await Updater.update() {
            case .upToDate: print("À jour :", Updater.currentVersion)
            case .installed(let version):
                print("Installée :", version)
                Updater.relaunchAfterExit()
            }
            exit(0)
        } catch {
            print("Échec :", error.localizedDescription)
            exit(1)
        }
    }
    dispatchMain()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
