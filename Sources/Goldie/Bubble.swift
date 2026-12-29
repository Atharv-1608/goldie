import AppKit

/// The speech bubble above the dog: a strip of the welcome window's meadow with a dark button. A glass of water or a bone stands on the
/// button, slides to its edge under the pointer, and falls off when clicked. Clicking never takes focus from the app in use.
final class Bubble {
    private let panel: NSPanel
    private let scene = Scene(frame: CGRect(origin: .zero, size: Scene.size))

    init() {
        panel = NSPanel(contentRect: scene.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = scene
    }

    /// Shows the bubble with its tail at `point`, kept inside `area`.
    func show(_ title: String, _ detail: String, prop: Picture, at point: CGPoint, in area: CGRect,
              onDone: @escaping () -> Void) {
        let size = Scene.size
        let x = min(max(point.x - size.width / 2, area.minX + 8), area.maxX - size.width - 8).rounded()
        let y = min(point.y, area.maxY - size.height - 8).rounded()
        scene.start(title, detail, prop: prop, tailX: min(max(point.x - x, 34), size.width - 34).rounded(), onDone: onDone)
        panel.setFrame(CGRect(x: x, y: y, width: size.width, height: size.height), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.displayIfNeeded()
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        scene.stop()
        panel.orderOut(nil)
    }
}

private final class Scene: NSView {
    /// The size of one pixel of the picture.
    private static let pixel: CGFloat = 2
    private static let tailHeight = 5 * pixel
    static let size = CGSize(width: 360, height: 152 + tailHeight)
    private static let rate = 24.0
    private static let fallTime = 0.45

    /// A dandelion seed by day, a firefly by night.
    private struct Seed { var x, y, speed, drift: Double }

    private let day = Picture.popupDay.load()
    private let night = Picture.popupNight.load()
    private var seeds: [Seed] = []
    private var timer: Timer?

    private var prop: NSImage?
    private var button: DarkButton?
    /// How far the prop has slid: 0 where it stands, 1 at the edge of the button.
    private var slide = 0.0
    /// Seconds since the click, while the prop falls.
    private var falling: Double?
    private var onDone: (() -> Void)?
    private var tailX: CGFloat = 0

    private var movesLittle: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    private var body: CGRect { CGRect(x: 0, y: Self.tailHeight, width: bounds.width, height: bounds.height - Self.tailHeight) }

    func start(_ title: String, _ detail: String, prop: Picture, tailX: CGFloat, onDone: @escaping () -> Void) {
        stop()
        self.tailX = tailX
        self.onDone = onDone
        self.prop = prop.load()
        slide = 0
        subviews.forEach { $0.removeFromSuperview() }

        let words = NSStackView(views: [Style.shadedLabel(title, 18, .bold), Style.shadedLabel(detail, 13, .medium)])
        words.orientation = .vertical
        words.alignment = .leading
        words.spacing = 2
        words.setFrameSize(words.fittingSize)
        words.setFrameOrigin(CGPoint(x: 18, y: bounds.maxY - 15 - words.frame.height))
        addSubview(words)

        let button = DarkButton("Done", hovered: prop == .glass ? "I drank!" : "I did it!") { [weak self] in self?.clicked() }
        button.frame = CGRect(x: bounds.maxX - 16 - 116, y: body.minY + 14, width: 116, height: 34)
        addSubview(button)
        self.button = button

        if seeds.isEmpty {
            seeds = (0..<12).map { _ in
                Seed(x: .random(in: 0...180), y: .random(in: 0...76), speed: .random(in: 1...3), drift: .random(in: 4...9))
            }
        }
        needsDisplay = true
        guard !movesLittle else { return }
        let timer = Timer(timeInterval: 1 / Self.rate, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        timer.tolerance = 0.01
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        falling = nil
        onDone = nil
    }

    private func clicked() {
        guard falling == nil else { return }
        if timer == nil { finish() } else { falling = 0 }
    }

    private func finish() {
        let done = onDone
        onDone = nil
        done?()
    }

    @objc private func tick() {
        let dt = 1 / Self.rate
        for index in seeds.indices {
            seeds[index].y -= seeds[index].speed * dt
            seeds[index].x += seeds[index].drift * dt
            if seeds[index].y < 0 { seeds[index].y = 76 }
            if seeds[index].x > 180 { seeds[index].x = 0 }
        }
        if let elapsed = falling {
            falling = elapsed + dt
            if elapsed + dt >= Self.fallTime + 0.2 {
                finish()
                return
            }
        } else {
            let goal = button?.isHovered == true ? 1.0 : 0.0
            slide += (goal - slide) * 0.16
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let p = Self.pixel, body = self.body, isDark = effectiveAppearance.isDark
        // The color of the grass at the bottom.
        Style.color(isDark ? 0x14304A : 0x2F7B49).setFill()
        for step in 0..<5 {
            let half = CGFloat(5 - step) * p
            CGRect(x: tailX - half, y: body.minY - CGFloat(step + 1) * p, width: 2 * half, height: p).fill()
        }

        NSGraphicsContext.saveGraphicsState()
        // Overlapping boxes make the stepped corners.
        let outline = NSBezierPath()
        for (across, down) in [(5 * p, 0), (3 * p, p), (2 * p, 2 * p), (p, 3 * p), (0, 5 * p)] {
            outline.appendRect(body.insetBy(dx: across, dy: down))
        }
        outline.addClip()
        // Hard pixels, not smooth ones.
        NSGraphicsContext.current?.imageInterpolation = .none
        if let backdrop = isDark ? night : day { backdrop.draw(in: body) } else { body.fill() }
        Style.color(isDark ? 0xFFE08A : 0xFFFFFF).withAlphaComponent(0.8).setFill()
        for seed in seeds {
            CGRect(x: seed.x.rounded(.down) * Double(p), y: Double(body.minY) + seed.y.rounded(.down) * Double(p),
                   width: Double(p), height: Double(p)).fill(using: .sourceOver)
        }
        drawProp()
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawProp() {
        guard let prop = prop, let button = button, let pixels = prop.representations.first else { return }
        let size = CGSize(width: pixels.pixelsWide * 3, height: pixels.pixelsHigh * 3)
        let part = CGFloat(min(1, (falling ?? 0) / Self.fallTime))
        let stand = button.frame.minX + 40, edge = button.frame.minX + 1
        var center = CGPoint(x: stand + (edge - stand) * CGFloat(slide), y: button.frame.maxY + size.height / 2)
        if falling != nil {
            let from = center.x
            center.x = from + (button.frame.minX - 22 - from) * min(1, part * 1.6)
            center.y -= (button.frame.height + 2) * part * part
        }
        NSGraphicsContext.saveGraphicsState()
        let turn = NSAffineTransform()
        turn.translateX(by: center.x, yBy: center.y)
        turn.rotate(byDegrees: falling == nil ? CGFloat(slide) * 5 : 5 + 85 * part)
        turn.concat()
        prop.draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
        NSGraphicsContext.restoreGraphicsState()
    }
}
