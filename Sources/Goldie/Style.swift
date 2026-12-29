import AppKit

/// The look shared by the welcome window and the reminder bubble.
enum Style {

    static func font(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont { .systemFont(ofSize: size, weight: weight) }

    static func label(_ string: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: string)
        label.font = font(size, weight)
        label.textColor = color
        return label
    }

    /// White text with a soft shadow, readable on the pictures.
    static func shadedLabel(_ string: String, _ size: CGFloat, _ weight: NSFont.Weight) -> NSTextField {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = CGSize(width: 0, height: -1)
        let lines = NSMutableParagraphStyle()
        lines.lineSpacing = 3
        return NSTextField(labelWithAttributedString: NSAttributedString(string: string, attributes: [
            .font: font(size, weight), .foregroundColor: NSColor.white, .shadow: shadow, .paragraphStyle: lines,
        ]))
    }

    static func color(_ light: Int, dark: Int? = nil) -> NSColor {
        func solid(_ hex: Int) -> NSColor {
            NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                    blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        guard let dark = dark else { return solid(light) }
        return NSColor(name: nil) { solid($0.isDark ? dark : light) }
    }
}

extension NSAppearance {
    var isDark: Bool { bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }
}

/// The pictures for the welcome window and the reminders.
enum Picture: String, CaseIterable {
    case day = "meadow-day", night = "meadow-night", title
    case popupDay = "popup-day", popupNight = "popup-night", glass = "popup-glass", treat = "popup-bone"

    func load() -> NSImage? {
        Bundle.main.url(forResource: rawValue, withExtension: "png", subdirectory: "look").flatMap { NSImage(contentsOf: $0) }
    }
}

/// The glass of water or the bone, in sharp pixels, in the middle of its space.
final class PixelPicture: NSView {
    private let image: NSImage?

    init(_ picture: Picture, size: CGSize) {
        image = picture.load()
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: size.width).isActive = true
        heightAnchor.constraint(equalToConstant: size.height).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func draw(_ dirtyRect: NSRect) {
        guard let image = image, let pixels = image.representations.first else { return }
        let size = CGSize(width: pixels.pixelsWide * 3, height: pixels.pixelsHigh * 3)
        NSGraphicsContext.current?.imageInterpolation = .none
        image.draw(in: CGRect(x: ((bounds.width - size.width) / 2).rounded(), y: ((bounds.height - size.height) / 2).rounded(),
                              width: size.width, height: size.height))
    }
}

/// A flat button with rounded corners.
final class FlatButton: NSButton {
    private let fill: NSColor
    private let border: NSColor?
    private let radius: CGFloat
    private let label: NSAttributedString
    private let onClick: () -> Void

    init(_ title: String, fontSize: CGFloat, fill: NSColor, ink: NSColor, border: NSColor? = nil, radius: CGFloat = 9,
         onClick: @escaping () -> Void) {
        self.fill = fill
        self.border = border
        self.radius = radius
        self.onClick = onClick
        label = NSAttributedString(string: title, attributes: [.font: Style.font(fontSize, .semibold), .foregroundColor: ink])
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        target = self
        action = #selector(clicked)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func clicked() { onClick() }

    override var intrinsicContentSize: NSSize { NSSize(width: ceil(label.size().width) + 30, height: 30) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill() }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: radius, yRadius: radius)
        fill.setFill()
        shape.fill()
        if isHighlighted {
            NSColor.black.withAlphaComponent(0.15).setFill()
            shape.fill()
        }
        if let border = border {
            border.setStroke()
            shape.stroke()
        }
        let size = label.size()
        label.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
    }
}

/// A dark button with a soft light along its top. Its words can change under the pointer.
final class DarkButton: NSButton {
    private(set) var isHovered = false
    private let words: String
    private let hoveredWords: String
    private let fontSize: CGFloat
    private let onClick: () -> Void

    init(_ title: String, hovered: String? = nil, fontSize: CGFloat = 13.5, onClick: @escaping () -> Void) {
        words = title
        hoveredWords = hovered ?? title
        self.fontSize = fontSize
        self.onClick = onClick
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        target = self
        action = #selector(clicked)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func clicked() { onClick() }

    override func mouseEntered(with event: NSEvent) { setHovered(true) }
    override func mouseExited(with event: NSEvent) { setHovered(false) }
    func setHovered(_ hovered: Bool) {
        isHovered = hovered
        needsDisplay = true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { NSBezierPath(roundedRect: bounds, xRadius: 10, yRadius: 10).fill() }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
        NSGradient(starting: Style.color(isHighlighted ? 0x1A1A1D : 0x3A3A40), ending: Style.color(0x121214))?
            .draw(in: shape, angle: isFlipped ? 90 : -90)
        NSColor.white.withAlphaComponent(0.18).setStroke()
        shape.stroke()
        let label = NSAttributedString(string: isHovered ? hoveredWords : words,
                                       attributes: [.font: Style.font(fontSize, .semibold), .foregroundColor: NSColor.white])
        let size = label.size()
        label.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
    }
}
