import AppKit

/// The look shared by the welcome window and the reminder bubble.
enum Style {
    static let ink = color(0x15233A)
    static let gold = color(0xF6B32D)
    static let onGold = color(0x2D1A05)
    static let surface = color(0xFFFFFF, dark: 0x262B55)
    static let text = color(0x1B2433, dark: 0xF3EFFF)
    static let quietText = color(0x5B6472, dark: 0xBDB9D6)

    static func font(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont { .systemFont(ofSize: size, weight: weight) }

    static func label(_ string: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) -> NSTextField {
        let label = NSTextField(labelWithString: string)
        label.font = font(size, weight)
        label.textColor = color
        return label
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
    case day = "meadow-day", night = "meadow-night", title, drop, bone

    func load() -> NSImage? {
        Bundle.main.url(forResource: rawValue, withExtension: "png", subdirectory: "look").flatMap { NSImage(contentsOf: $0) }
    }
}

/// The water drop or the bone, drawn as a sticker.
final class Sticker: NSImageView {
    init(_ picture: Picture, size: CGFloat) {
        super.init(frame: .zero)
        image = picture.load()
        imageScaling = .scaleProportionallyUpOrDown
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: size).isActive = true
        heightAnchor.constraint(equalToConstant: size).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// With a soft shadow, so the white edge also shows on the white bubble.
    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = CGSize(width: 0, height: -1)
        shadow.set()
        super.draw(dirtyRect)
        NSGraphicsContext.restoreGraphicsState()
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
