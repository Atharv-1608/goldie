import AppKit
import GoldieCore

/// Draws the dog with two image layers, so one pose can fade into the next.
final class DogView: NSView {
    /// Artwork canvas, in source pixels. See tools/make_sprites.py.
    static let canvas = CGSize(width: 1120, height: 700)
    static let feet: CGFloat = 16
    /// Distance covered by one step in the walking pictures.
    static let stride: CGFloat = 228

    private let groundShadow = CALayer()
    private let dog = CALayer()
    private let base = CALayer()
    private let overlay = CALayer()
    private let originals: [Pose: CGImage]
    /// The pictures at the size shown, so they aren't scaled down again for every frame.
    private var images: [Pose: CGImage] = [:]

    private var shown: Pose = .stand
    private var fadingFrom: Pose?
    private var fade = 1.0
    private var time = 0.0
    private var shownContents: (base: Pose?, overlay: Pose?)

    /// False while one pose is still fading into the next.
    var isSettled: Bool { fade >= 1 }

    init(images: [Pose: CGImage], scale: CGFloat) {
        originals = images
        super.init(frame: .zero)
        let root = CALayer()
        layer = root
        wantsLayer = true
        groundShadow.contents = Self.shadowPicture()
        root.addSublayer(groundShadow)
        root.addSublayer(dog)
        for sprite in [base, overlay] {
            sprite.contentsGravity = .resize
            dog.addSublayer(sprite)
        }
        setScale(scale)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func setScale(_ scale: CGFloat) {
        let size = CGSize(width: Self.canvas.width * scale, height: Self.canvas.height * scale)
        setFrameSize(size)
        // Twice the size in points, for Retina screens.
        images = originals.mapValues { Self.resized($0, width: Int(size.width * 2), height: Int(size.height * 2)) ?? $0 }
        shownContents = (nil, nil)
        withoutAnimation {
            // Anchor at the feet, so breathing and tilting never lift them.
            dog.anchorPoint = CGPoint(x: 0.5, y: Self.feet / Self.canvas.height)
            dog.bounds = CGRect(origin: .zero, size: size)
            base.frame = dog.bounds
            overlay.frame = dog.bounds
        }
    }

    func update(brain: DogBrain, dt: Double) {
        time += dt
        let walking = brain.activity == .walking
        let isStep = walking && (shown == .walk1 || shown == .walk2)
        if brain.pose != shown {
            // Steps blend inside the step itself; every other change gets a short fade.
            fadingFrom = isStep ? nil : shown
            fade = isStep ? 1 : 0
            shown = brain.pose
        }
        if fade < 1 { fade = min(1, fade + dt / 0.22) }

        var from = shown, to: Pose?, mix = 0.0
        if let old = fadingFrom, fade < 1 {
            from = old; to = shown; mix = fade
        } else if walking && brain.stepProgress > 0.8 {
            to = shown == .walk1 ? .walk2 : .walk1
            mix = (brain.stepProgress - 0.8) / 0.2
        }

        let scale = bounds.width / Self.canvas.width
        let lift = walking ? CGFloat(sin(.pi * brain.stepProgress)) * 15 * scale : 0
        let tilt = walking ? sin(.pi * brain.stepProgress) * (shown == .walk1 ? 1 : -1) * 0.014 : 0
        let asleep = shown == .sleep
        // Perfectly still while asleep, so nothing has to be redrawn.
        let breath = walking || asleep ? 0 : sin(2 * .pi * time / 3) * 0.006

        withoutAnimation {
            if shownContents.base != from { base.contents = images[from] }
            base.opacity = to == nil ? 1 : Float(min(1, 2 * (1 - mix)))
            if shownContents.overlay != to { overlay.contents = to.flatMap { images[$0] } }
            shownContents = (from, to)
            overlay.opacity = Float(mix)

            dog.position = CGPoint(x: bounds.midX, y: Self.feet * scale + lift)
            var transform = CATransform3DMakeScale(brain.facingRight ? 1 : -1, 1 + CGFloat(breath), 1)
            transform = CATransform3DRotate(transform, CGFloat(tilt), 0, 0, 1)
            dog.transform = transform

            let front = shown == .sitFront || shown == .happy
            let width = bounds.width * (asleep ? 0.92 : front ? 0.46 : 0.70) * (1 - lift / bounds.height)
            // Tall enough to reach the paws and body that are further back.
            let height = (asleep ? 110 : front ? 80 : 70) * scale
            groundShadow.frame = CGRect(x: bounds.midX - width / 2, y: 0, width: width, height: height)
        }
    }

    private static func makeContext(_ width: Int, _ height: Int) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    private static func resized(_ image: CGImage, width: Int, height: Int) -> CGImage? {
        guard width < image.width, let context = makeContext(width, height) else { return image }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    /// A soft round spot. It is squashed into an ellipse under the dog.
    private static func shadowPicture() -> CGImage? {
        let colors = [0.34, 0.24, 0].map { NSColor.black.withAlphaComponent($0).cgColor } as CFArray
        guard let context = makeContext(128, 128),
              let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.55, 1]) else { return nil }
        let center = CGPoint(x: 64, y: 64)
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: 64, options: [])
        return context.makeImage()
    }

    private func withoutAnimation(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }
}
