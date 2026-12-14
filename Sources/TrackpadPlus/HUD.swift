import AppKit
import SwiftUI

/// Petit indicateur affiché du côté de l'écran qui correspond au geste.
final class HUD {
    enum Place { case left, right, topLeft, topRight }

    final class Model: ObservableObject {
        @Published var symbol = "speaker.wave.2.fill"
        @Published var level: Double?
    }

    private struct Content: View {
        @ObservedObject var model: Model
        var body: some View {
            VStack(spacing: 12) {
                if let level = model.level {
                    GeometryReader { geo in
                        ZStack(alignment: .bottom) {
                            Capsule().fill(.primary.opacity(0.15))
                            Capsule().fill(.primary.opacity(0.85)).frame(height: geo.size.height * level)
                        }
                        .clipShape(Capsule())
                    }
                    .frame(width: 8)
                }
                Image(systemName: model.symbol).font(.system(size: 20, weight: .medium)).frame(width: 30, height: 26)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private let model = Model()
    private var hideWork: DispatchWorkItem?
    private lazy var panel: NSPanel = {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.contentView = NSHostingView(rootView: Content(model: model))
        return p
    }()

    func show(_ symbol: String, level: Float? = nil, at place: Place) {
        model.symbol = symbol
        model.level = level.map(Double.init)
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame, margin = 20.0
        let size = level == nil ? NSSize(width: 56, height: 56) : NSSize(width: 56, height: 200)
        let onLeft = place == .left || place == .topLeft
        let x = onLeft ? area.minX + margin : area.maxX - margin - size.width
        let y = place == .left || place == .right ? area.midY - size.height / 2 : area.maxY - margin - size.height
        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.panel.orderOut(nil) }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }
}
