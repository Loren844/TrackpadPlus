import AppKit
import GestureCore

/// Traduit les gestes en actions.
final class Controller {
    private let hud = HUD()
    let clicks = ClickFilter()
    var travelForFullRange = 60.0 // mm à parcourir pour aller de 0 à 100 %

    private var level: Float?
    private var cursorAtTouch = CGPoint.zero

    init() {
        clicks.claimClick = { Trackpad.shared.claimClick() }
        clicks.onCorner = { [weak self] in self?.corner($0) }
    }

    func handle(_ event: GestureEvent) {
        switch event {
        case .touchBegan:
            clicks.cancelExpectation()
            cursorAtTouch = CGEvent(source: nil)?.location ?? .zero
        case .slideBegan(let edge):
            level = edge == .left ? Volume.level : Brightness.level
            CGAssociateMouseAndMouseCursorPosition(0)
            CGWarpMouseCursorPosition(cursorAtTouch)
            haptic()
            show(edge)
        case .slideMoved(let edge, let mm):
            // Certaines versions de macOS ignorent la dissociation en arrière-plan.
            CGWarpMouseCursorPosition(cursorAtTouch)
            slide(edge, by: Float(mm / travelForFullRange))
        case .slideEnded:
            CGAssociateMouseAndMouseCursorPosition(1)
            level = nil
        case .cornerTapped(let c):
            clicks.expectClick()
            corner(c)
        }
    }

    private func slide(_ edge: Edge, by delta: Float) {
        guard let old = level else { return }
        let new = min(max(old + delta, 0), 1)
        guard new != old else { return }
        level = new
        switch edge {
        case .left:
            if Volume.isMuted, delta > 0 { Volume.setMuted(false) }
            Volume.set(new)
        case .right:
            Brightness.set(new)
        }
        if new == 0 || new == 1 { haptic() }
        show(edge)
    }

    private func show(_ edge: Edge) {
        switch edge {
        case .left:
            guard let level else { return hud.show("speaker.badge.exclamationmark.fill", at: .left) }
            hud.show(Volume.isMuted || level == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill", level: level, at: .left)
        case .right:
            guard let level else { return hud.show("sun.max.trianglebadge.exclamationmark", at: .right) }
            hud.show("sun.max.fill", level: level, at: .right)
        }
    }

    private func corner(_ corner: Corner) {
        haptic()
        switch corner {
        case .topRight:
            let ok = Volume.setMuted(!Volume.isMuted)
            hud.show(!ok ? "speaker.badge.exclamationmark.fill" : Volume.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                     at: .topRight)
        case .topLeft:
            guard AXIsProcessTrusted() else {
                hud.show("lock.fill", at: .topLeft)
                return AppDelegate.requestAccessibility()
            }
            Media.playPause()
            hud.show("playpause.fill", at: .topLeft)
        }
    }

    private func haptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }
}
