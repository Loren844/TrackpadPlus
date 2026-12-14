import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let controller = Controller()
    private let defaults = UserDefaults.standard
    private var statusItem: NSStatusItem!
    private var permissionTimer: Timer?

    // Distance (mm) pour parcourir toute l'échelle, largeur (mm) de la bande sensible.
    private let speeds: [(String, Double)] = [("Lente", 90), ("Normale", 60), ("Rapide", 40)]
    private let widths: [(String, Double)] = [("Fine (5 mm)", 5), ("Normale (7 mm)", 7), ("Large (10 mm)", 10)]

    static func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    func applicationDidFinishLaunching(_: Notification) {
        defaults.register(defaults: ["enabled": true, "travel": 60.0, "edge": 7.0])

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.and.hand.point.up.left", accessibilityDescription: "TrackpadPlus")
        statusItem.menu = NSMenu()
        statusItem.menu?.delegate = self

        Trackpad.shared.onEvent = { [controller] in controller.handle($0) }
        Trackpad.shared.allowStart = {
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) > 0.5
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            // Le trackpad met un instant à revenir après la veille.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.apply() }
        }
        apply()

        if !controller.clicks.start() {
            Self.requestAccessibility()
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
                if self?.controller.clicks.start() == true { timer.invalidate() }
            }
        }
    }

    func applicationWillTerminate(_: Notification) { Trackpad.shared.stop() }

    private func apply() {
        controller.travelForFullRange = defaults.double(forKey: "travel")
        Trackpad.shared.config.edgeWidth = defaults.double(forKey: "edge")
        let enabled = defaults.bool(forKey: "enabled")
        enabled ? Trackpad.shared.start() : Trackpad.shared.stop()
        statusItem.button?.appearsDisabled = !enabled
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add(to: menu, "Activer les gestes", #selector(toggleEnabled), on: defaults.bool(forKey: "enabled"))
        menu.addItem(.separator())
        menu.addItem(choice("Vitesse des glissements", speeds, key: "travel"))
        menu.addItem(choice("Largeur des bords", widths, key: "edge"))
        menu.addItem(.separator())
        if !AXIsProcessTrusted() {
            add(to: menu, "⚠️ Autoriser lecture/pause…", #selector(openAccessibility))
        }
        add(to: menu, "Ouvrir au démarrage", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add(to: menu, "Redétecter le trackpad", #selector(rescan))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quitter TrackpadPlus", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
    }

    private func add(to menu: NSMenu, _ title: String, _ action: Selector, on: Bool = false) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        menu.addItem(item)
    }

    private func choice(_ title: String, _ options: [(String, Double)], key: String) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: ""), sub = NSMenu()
        for (name, value) in options {
            let item = NSMenuItem(title: name, action: #selector(choose), keyEquivalent: "")
            item.target = self
            item.representedObject = (key, value)
            item.state = defaults.double(forKey: key) == value ? .on : .off
            sub.addItem(item)
        }
        parent.submenu = sub
        return parent
    }

    @objc private func choose(_ item: NSMenuItem) {
        guard let (key, value) = item.representedObject as? (String, Double) else { return }
        defaults.set(value, forKey: key)
        apply()
    }
    @objc private func toggleEnabled() {
        defaults.set(!defaults.bool(forKey: "enabled"), forKey: "enabled")
        apply()
    }
    @objc private func rescan() { apply() }
    @objc private func openAccessibility() {
        Self.requestAccessibility()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let alert = NSAlert(error: error)
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
