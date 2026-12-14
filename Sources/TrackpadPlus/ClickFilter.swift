import ApplicationServices
import GestureCore

/// Avale le clic produit par un appui dans un coin, pour ne pas cliquer en même
/// temps sous le pointeur. Demande l'autorisation Accessibilité.
final class ClickFilter {
    /// Appelé sur un clic : renvoie le coin concerné si un doigt s'y trouve.
    var claimClick: () -> Corner? = { nil }
    var onCorner: (Corner) -> Void = { _ in }

    private var tap: CFMachPort?
    private var swallowUntil = 0.0
    private var swallowingUp = false
    var isRunning: Bool { tap != nil }

    /// « Toucher pour cliquer » envoie son clic juste après le lever du doigt.
    func expectClick() { swallowUntil = Trackpad.now + 0.5 }
    func cancelExpectation() { swallowUntil = 0 }

    @discardableResult
    func start() -> Bool {
        if tap != nil { return true }
        guard AXIsProcessTrusted() else { return false }
        let mask = CGEventMask(1 << CGEventType.leftMouseDown.rawValue | 1 << CGEventType.leftMouseUp.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, info in
            let filter = Unmanaged<ClickFilter>.fromOpaque(info!).takeUnretainedValue()
            return filter.shouldSwallow(type) ? nil : Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = port
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        return true
    }

    private func shouldSwallow(_ type: CGEventType) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .leftMouseDown:
            if Trackpad.now < swallowUntil {
                swallowUntil = 0
                swallowingUp = true
            } else if let corner = claimClick() {
                swallowingUp = true
                DispatchQueue.main.async { self.onCorner(corner) }
            } else {
                swallowingUp = false
            }
            return swallowingUp
        case .leftMouseUp:
            defer { swallowingUp = false }
            return swallowingUp
        default:
            return false
        }
    }
}
