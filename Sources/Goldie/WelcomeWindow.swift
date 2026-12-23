import AppKit

/// Introduces Goldie and asks before anything appears on the desktop.
final class WelcomeWindow: NSObject {
    struct Choices {
        var water: Int
        var rest: Int
    }

    /// Goldie in a pixel-art meadow, by day in light mode and by night in dark mode.
    private final class Meadow: NSView {
        private let day = Picture.day.load()
        private let night = Picture.night.load()
        private let title = Picture.title.load()

        // Everything is placed from the top left corner.
        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { true }

        override func draw(_ dirtyRect: NSRect) {
            let picture = effectiveAppearance.isDark ? night : day
            // No smoothing, so the pixels stay sharp.
            picture?.draw(in: bounds, from: .zero, operation: .copy, fraction: 1, respectFlipped: true,
                          hints: [.interpolation: NSImageInterpolation.none.rawValue])
            title?.draw(in: CGRect(x: 29, y: 22, width: 480, height: 150), from: .zero, operation: .sourceOver, fraction: 1,
                        respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
        }
    }

    /// The dark see-through row behind a reminder time.
    private final class Glass: NSView {
        override func draw(_ dirtyRect: NSRect) {
            let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 9, yRadius: 9)
            Style.color(0x0A262C).withAlphaComponent(0.72).setFill()
            shape.fill()
            NSColor.white.withAlphaComponent(0.18).setStroke()
            shape.stroke()
        }
    }

    /// Three times the 240 x 176 pixels of the meadow.
    private static let size = CGSize(width: 720, height: 528)
    private static let left: CGFloat = 36

    private let window: NSWindow
    private let waterMenu = NSPopUpButton()
    private let restMenu = NSPopUpButton()
    private let done: (Choices?) -> Void

    /// Times are in minutes, and 0 is off. `done` gets the choices, or nil for "Not now".
    init(water: Int, rest: Int, done: @escaping (Choices?) -> Void) {
        self.done = done
        window = NSWindow(contentRect: CGRect(origin: .zero, size: Self.size),
                          styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        super.init()
        fill(waterMenu, chosen: water)
        fill(restMenu, chosen: rest)

        let intro = words("Your new desktop dog. Goldie walks,\nsits and naps while you work.", 17, .medium)
        let start = FlatButton("Let Goldie walk", fontSize: 14.5, fill: .white, ink: Style.ink) { [weak self] in self?.accept() }
        start.keyEquivalent = "\r"
        let notNow = FlatButton("Not now", fontSize: 14.5, fill: Style.color(0x0A2650).withAlphaComponent(0.42), ink: .white,
                                border: NSColor.white.withAlphaComponent(0.22)) { [weak self] in self?.decline() }
        notNow.keyEquivalent = "\u{1b}"
        let note = words("Pause or change this any time from the paw in the menu bar.", 12, .medium)

        let meadow = Meadow(frame: CGRect(origin: .zero, size: Self.size))
        func place(_ view: NSView, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            view.frame = CGRect(x: x, y: y, width: width, height: height)
            meadow.addSubview(view)
        }
        // Labels have 2 points of space on both sides.
        place(intro, Self.left - 2, 184, 340, 50)
        place(start, Self.left, 250, 158, 42)
        place(notNow, Self.left + 168, 250, 96, 42)
        place(row(.drop, "Water reminder", waterMenu), Self.left, 393, 372, 46)
        place(row(.bone, "Break reminder", restMenu), Self.left, 444, 372, 46)
        place(note, Self.left - 2, 498, 380, 18)

        window.contentView = meadow
        window.title = "Meet Goldie"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        window.isReleasedWhenClosed = false
        window.setContentSize(Self.size)
        window.center()
    }

    /// White text with a soft shadow, readable on the picture.
    private func words(_ string: String, _ size: CGFloat, _ weight: NSFont.Weight) -> NSTextField {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = CGSize(width: 0, height: -1)
        let lines = NSMutableParagraphStyle()
        lines.lineSpacing = 3
        return NSTextField(labelWithAttributedString: NSAttributedString(string: string, attributes: [
            .font: Style.font(size, weight), .foregroundColor: NSColor.white, .shadow: shadow, .paragraphStyle: lines,
        ]))
    }

    private func row(_ picture: Picture, _ name: String, _ menu: NSPopUpButton) -> NSView {
        let row = Glass()
        // The row is dark in both modes, so its menu needs light text.
        row.appearance = NSAppearance(named: .darkAqua)
        let sticker = Sticker(picture, size: 32)
        let label = Style.label(name, 14, .semibold, .white)
        menu.isBordered = false
        menu.font = Style.font(14, .regular)
        menu.setAccessibilityLabel(name)
        for view in [sticker, label, menu] {
            view.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(view)
            view.centerYAnchor.constraint(equalTo: row.centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            sticker.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 7),
            label.leadingAnchor.constraint(equalTo: sticker.trailingAnchor, constant: 6),
            menu.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -10),
        ])
        return row
    }

    private func fill(_ menu: NSPopUpButton, chosen: Int) {
        for value in Set(reminderMinutes + [chosen]).sorted() {
            menu.addItem(withTitle: value == 0 ? "Off" : value == 1 ? "Every minute" : "Every \(value) minutes")
            menu.lastItem?.tag = value
        }
        menu.selectItem(withTag: chosen)
    }

    func bringToFront() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func accept() {
        window.orderOut(nil)
        done(Choices(water: waterMenu.selectedTag(), rest: restMenu.selectedTag()))
    }

    private func decline() {
        window.orderOut(nil)
        done(nil)
    }
}
