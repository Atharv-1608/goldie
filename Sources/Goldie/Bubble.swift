import AppKit

/// The speech bubble above the dog. Clicking it never takes focus from the app in use.
final class Bubble {
    /// The size of one "pixel" of the outline.
    private static let pixel: CGFloat = 3
    private static let tailHeight = 3 * pixel

    private final class Shape: NSView {
        /// Where the tail points, from the left edge.
        var tailX: CGFloat = 0

        override func draw(_ dirtyRect: NSRect) {
            let p = Bubble.pixel
            let body = CGRect(x: 0, y: Bubble.tailHeight, width: bounds.width, height: bounds.height - Bubble.tailHeight)
            Style.surface.setFill()
            // Overlapping boxes make the stepped corners.
            for (across, down) in [(3 * p, 0), (p, p), (0, 3 * p)] {
                body.insetBy(dx: across, dy: down).fill()
            }
            for step in 0..<3 {
                let half = CGFloat(3 - step) * p
                CGRect(x: tailX - half, y: body.minY - CGFloat(step + 1) * p, width: 2 * half, height: p).fill()
            }
        }
    }

    private let panel: NSPanel
    private let shape = Shape()

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = shape
    }

    /// Shows the bubble with its tail at `point`, kept inside `area`.
    func show(_ title: String, _ detail: String, sticker: Picture, at point: CGPoint, in area: CGRect,
              onDone: @escaping () -> Void) {
        shape.subviews.forEach { $0.removeFromSuperview() }
        let words = NSStackView(views: [Style.label(title, 16, .bold, Style.text), Style.label(detail, 12.5, .regular, Style.quietText)])
        words.orientation = .vertical
        words.alignment = .leading
        words.spacing = 2
        let button = FlatButton("Done", fontSize: 12.5, fill: Style.gold, ink: Style.onGold, radius: 8, onClick: onDone)
        let row = NSStackView(views: [Sticker(sticker, size: 46), words, button])
        row.spacing = 10
        row.setCustomSpacing(52, after: words)
        row.edgeInsets = NSEdgeInsets(top: 11, left: 12, bottom: 11, right: 18)
        row.translatesAutoresizingMaskIntoConstraints = false
        shape.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: shape.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: shape.trailingAnchor),
            row.topAnchor.constraint(equalTo: shape.topAnchor),
            row.bottomAnchor.constraint(equalTo: shape.bottomAnchor, constant: -Self.tailHeight),
            // The sticker and its margins. The row alone would only be as tall as the words.
            row.heightAnchor.constraint(equalToConstant: 68),
        ])

        let fitting = shape.fittingSize
        let size = CGSize(width: ceil(fitting.width), height: ceil(fitting.height))
        let x = min(max(point.x - size.width / 2, area.minX + 8), area.maxX - size.width - 8).rounded()
        let y = min(point.y, area.maxY - size.height - 8).rounded()
        shape.tailX = min(max(point.x - x, 34), size.width - 34).rounded()
        panel.setFrame(CGRect(x: x, y: y, width: size.width, height: size.height), display: true)
        shape.needsDisplay = true
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.displayIfNeeded()
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            panel.animator().alphaValue = 1
        }
    }

    func hide() { panel.orderOut(nil) }
}
