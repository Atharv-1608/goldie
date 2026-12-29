import AppKit
import GoldieCore

/// The names of the pictures, such as walk-00 to walk-38.
let dogPictures: [Pose: [String]] = {
    func names(_ pose: Pose, _ count: Int) -> [String] { (0..<count).map { String(format: "\(pose.rawValue)-%02d", $0) } }
    return [.walk: names(.walk, DogBrain.walkPictures), .sit: names(.sit, DogBrain.sitPictures),
            .start: names(.start, DogBrain.startPictures), .turn: names(.turn, DogBrain.turnPictures), .lie: names(.lie, DogBrain.liePictures)]
}()

/// A picture without its empty edges, and where it belongs on the canvas.
struct Sprite {
    let image: CGImage
    let frame: CGRect
}

/// Where the shadow of a pose falls: how far ahead of the middle, how wide, and how deep.
private struct Shadow {
    static let side = Shadow(ahead: 0, width: 0.70, depth: 70)
    static let front = Shadow(ahead: DogView.frontOffset, width: 0.46, depth: 80)
    static let lying = Shadow(ahead: 60, width: 0.82, depth: 100)

    var ahead: CGFloat, width: CGFloat, depth: CGFloat

    func mixed(_ other: Shadow, _ part: CGFloat) -> Shadow {
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * part }
        return Shadow(ahead: mix(ahead, other.ahead), width: mix(width, other.width), depth: mix(depth, other.depth))
    }
}

/// Draws the dog picture by picture.
final class DogView: NSView {
    /// Artwork canvas, in source pixels. The pictures are stored at three quarters of this size.
    static let canvas = CGSize(width: 1120, height: 700)
    static let feet: CGFloat = 16
    /// Distance covered by one loop of the walking pictures.
    static let stride: CGFloat = 621
    /// From the middle of the canvas to the dog that sits facing the user.
    static let frontOffset: CGFloat = 89

    private let groundShadow = CALayer()
    private let dog = CALayer()
    private let picture = CALayer()

    private let files: [String: URL]
    /// The pictures at the size shown, so they aren't scaled down again for every frame.
    private var sprites: [String: Sprite] = [:]

    private var shownName: String?

    init(files: [String: URL], scale: CGFloat) {
        self.files = files
        super.init(frame: .zero)
        let root = CALayer()
        layer = root
        wantsLayer = true
        groundShadow.contents = Self.shadowPicture()
        root.addSublayer(groundShadow)
        root.addSublayer(dog)
        picture.contentsGravity = .resize
        dog.addSublayer(picture)
        setScale(scale)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func setScale(_ scale: CGFloat) {
        let size = CGSize(width: Self.canvas.width * scale, height: Self.canvas.height * scale)
        setFrameSize(size)
        loadSprites(width: Int(size.width * 2), height: Int(size.height * 2))
        shownName = nil
        withoutAnimation {
            // Anchor at the feet, on the ground.
            dog.anchorPoint = CGPoint(x: 0.5, y: Self.feet / Self.canvas.height)
            dog.bounds = CGRect(origin: .zero, size: size)
        }
    }

    /// Reads every picture at twice the size in points, for Retina screens. Full-size pictures aren't kept in memory.
    private func loadSprites(width: Int, height: Int) {
        let all = Array(files), lock = NSLock()
        var loaded: [String: Sprite] = [:]
        DispatchQueue.concurrentPerform(iterations: all.count) { index in
            autoreleasepool {
                guard let sprite = loadImage(all[index].value).flatMap({ Self.sprite($0, width: width, height: height) }) else { return }
                lock.lock()
                loaded[all[index].key] = sprite
                lock.unlock()
            }
        }
        sprites = loaded
    }

    func update(brain: DogBrain) {
        let pose = brain.pose
        let names = dogPictures[pose] ?? []
        let index = max(0, min(names.count - 1, Int(brain.place)))
        // The dog is drawn exactly where its picture belongs, so planted paws stay put.
        let nudge = pose == .walk ? CGFloat(Double(index) - brain.place) / CGFloat(DogBrain.walkPictures) * Self.stride : 0
        let scale = bounds.width / Self.canvas.width

        withoutAnimation {
            if names[index] != shownName, let sprite = sprites[names[index]] {
                shownName = names[index]
                picture.contents = sprite.image
                picture.frame = sprite.frame
            }
            dog.position = CGPoint(x: bounds.midX + (brain.facingRight ? nudge : -nudge) * scale, y: Self.feet * scale)
            dog.transform = CATransform3DMakeScale(brain.facingRight ? 1 : -1, 1, 1)

            // The shadow follows the body as it turns to the user or lies down.
            let shadow: Shadow
            switch pose {
            case .walk, .start: shadow = .side
            case .sit: shadow = Shadow.side.mixed(.front, CGFloat(min(1, max(0, (brain.place - 12) / 35))))
            case .turn: shadow = .front
            case .lie: shadow = Shadow.front.mixed(.lying, CGFloat(min(1, brain.place / 70)))
            }
            let center = bounds.midX + (brain.facingRight ? shadow.ahead : -shadow.ahead) * scale
            let width = shadow.width * bounds.width
            groundShadow.frame = CGRect(x: center - width / 2, y: 0, width: width, height: shadow.depth * scale)
        }
    }

    private static func makeContext(_ width: Int, _ height: Int) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// Scales a picture down and cuts off its empty edges, which would only take up memory.
    private static func sprite(_ picture: CGImage, width: Int, height: Int) -> Sprite? {
        guard let context = makeContext(width, height) else { return nil }
        context.interpolationQuality = .high
        context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else { return nil }
        let pixels = data.assumingMemoryBound(to: UInt8.self), rowBytes = context.bytesPerRow
        // Rows are counted from the top.
        var left = width, right = -1, top = height, bottom = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * rowBytes + x * 4 + 3] > 0 {
                left = min(left, x)
                right = max(right, x)
                top = min(top, y)
                bottom = max(bottom, y)
            }
        }
        guard right >= left, bottom >= top, let whole = context.makeImage() else { return nil }
        let box = CGRect(x: left, y: height - 1 - bottom, width: right - left + 1, height: bottom - top + 1)
        // Drawn again, because a cropped image would keep all of the original in memory.
        guard let small = makeContext(Int(box.width), Int(box.height)) else { return nil }
        small.draw(whole, in: CGRect(x: -box.minX, y: -box.minY, width: CGFloat(width), height: CGFloat(height)))
        return small.makeImage().map {
            Sprite(image: $0, frame: CGRect(x: box.minX / 2, y: box.minY / 2, width: box.width / 2, height: box.height / 2))
        }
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
