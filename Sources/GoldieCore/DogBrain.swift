import Foundation

/// Which set of pictures shows the dog.
/// walk is a loop. sit starts where that loop starts and ends with the dog sitting and facing the user.
/// The last part of sit, played backwards, is getting up. start is the first step after that. turn swaps the sides of the dog while it sits.
/// lie goes from sitting to sleeping, and its last picture is the sleeping dog. Played backwards, it is waking up.
public enum Pose: String, CaseIterable {
    case walk, sit, start, turn, lie
}

/// Decides what the dog does and where it is. No drawing and no AppKit here.
public final class DogBrain {
    public enum Activity: Equatable {
        case walking, sittingDown, sitting, turning, gettingUp, steppingOff, lyingDown, sleeping, wakingUp
    }

    private static let movingRate = 34.5, sittingRate = 10.0, lyingRate = 26.0
    /// How many pictures there are.
    public static let walkPictures = 39, sitPictures = 89, startPictures = 6, turnPictures = 8, liePictures = 89
    /// In sit: the first pictures join it to the walk, the dog stands at `standing`, is down at `seated`, and only breathes and pants after that.
    static let joinPictures = 4, standing = 15, down = 47, seated = 73
    /// The picture of the walk that follows the first step.
    private static let firstWalkPicture = 3
    /// In sit: how far the dog still walks after the join, in walks of one loop, and how many pictures that takes.
    private static let glide = 75.0 / 621, glidePictures = 23.0
    /// Time to sit before getting up after sleep.
    private static let wakingTime = 1.5

    /// Horizontal centre of the picture, in points.
    public private(set) var x: Double
    public private(set) var facingRight = true
    public private(set) var activity: Activity = .sitting
    /// The picture to show, counted from 0. Between two pictures while the dog moves.
    public private(set) var place = Double(DogBrain.seated)

    public var pose: Pose {
        switch activity {
        case .walking: return .walk
        case .sittingDown, .sitting, .gettingUp: return .sit
        case .steppingOff: return .start
        case .turning: return .turn
        case .lyingDown, .sleeping, .wakingUp: return .lie
        }
    }

    /// How many pictures a second the dog needs now.
    public var pictureRate: Double {
        switch activity {
        case .sitting: return Self.sittingRate
        case .lyingDown: return Self.lyingRate
        default: return Self.movingRate
        }
    }

    /// Seconds without keyboard or mouse input before the dog falls asleep.
    public var sleepAfter: Double = 120
    /// Points covered by one loop of the walk. Must match the drawn size so paws don't slide.
    public var stride: Double
    /// Points from the middle of the picture to the dog when it sits facing the user.
    public var frontOffset: Double

    public var isNapping: Bool { napRequested || activity == .lyingDown || activity == .sleeping }

    /// True while the dog has been called to show something.
    public private(set) var isHeld = false

    private var bounds: ClosedRange<Double>
    /// How long the dog has been sitting or asleep, and how long it wants to sit.
    private var elapsed = 0.0, sitTime = 2.0
    /// Pictures of the walk that are behind the dog and still to come.
    private var walked = 0.0, left = 0.0
    private var sittingForwards = true
    private var turnsFirst = false
    private var napRequested = false
    private var napIsManual = false
    private var random: () -> Double

    public init(x: Double, bounds: ClosedRange<Double>, stride: Double, frontOffset: Double,
                random: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.bounds = bounds
        self.stride = stride
        self.frontOffset = frontOffset
        self.random = random
        self.x = min(max(x, bounds.lowerBound), bounds.upperBound)
    }

    public func setBounds(_ new: ClosedRange<Double>) {
        bounds = new
        x = min(max(x, new.lowerBound), new.upperBound)
        // A walk planned for the old screen size could run off the new one.
        if activity == .walking { shortenWalk(to: loops(right: facingRight)) }
    }

    public func nap() {
        guard !isNapping && !isHeld else { return }
        napRequested = true
        napIsManual = true
        comeToRest()
    }

    public func wake() {
        napRequested = false
        if activity == .lyingDown || activity == .sleeping { activity = .wakingUp }
    }

    /// Makes the dog stop and sit facing the user until `release()`.
    public func hold() {
        isHeld = true
        wake()
        comeToRest()
    }

    public func release() {
        guard isHeld else { return }
        isHeld = false
        elapsed = 0
        sitTime = between(0.5, 1.5)
    }

    public func update(dt: Double, idleSeconds: Double) {
        if isHeld {
            // Stay put until released.
        } else if idleSeconds >= sleepAfter && !isNapping {
            napRequested = true
            napIsManual = false
            comeToRest()
        } else if idleSeconds < 2 && isNapping && !napIsManual {
            wake()
        }

        elapsed += dt
        let pictures = dt * pictureRate
        switch activity {
        case .walking: walk(pictures)
        case .sittingDown: sitDown(pictures)
        case .sitting: sit(dt)
        case .turning: turn(pictures)
        case .gettingUp: getUp(pictures)
        case .steppingOff: stepOff(pictures)
        case .lyingDown: lieDown(pictures)
        case .sleeping: break
        case .wakingUp: wakeUp(pictures)
        }
    }

    // MARK: - Moving

    private func between(_ low: Double, _ high: Double) -> Double { low + (high - low) * random() }

    private func move(by distance: Double) {
        x += facingRight ? distance : -distance
        x = min(max(x, bounds.lowerBound), bounds.upperBound)
    }

    /// Starts and ends gently: slower next to the sitting pictures, at full speed ten pictures away from them.
    private func walk(_ pictures: Double) {
        let step = min(left, pictures * min(1, 0.6 + 0.05 * min(walked, left)))
        walked += step
        left -= step
        place = (place + step).truncatingRemainder(dividingBy: Double(Self.walkPictures))
        move(by: step * stride / Double(Self.walkPictures))
        if left < 0.01 {
            activity = .sittingDown
            place = 0
        }
    }

    private func sitDown(_ pictures: Double) {
        let step = min(pictures, Double(Self.seated) - place)
        move(by: distance(from: place, to: place + step))
        place += step
        if place >= Double(Self.seated) - 0.01 { sit(for: between(4, 11)) }
    }

    /// How far the dog moves between two places in the sitting pictures.
    private func distance(from: Double, to: Double) -> Double {
        func covered(_ place: Double) -> Double {
            let join = Double(Self.joinPictures)
            if place < join { return (place - join) * stride * 0.012 }
            let rest = 1 - min(1, (place - join) / Self.glidePictures)
            return stride * Self.glide * (1 - rest * rest)
        }
        return covered(to) - covered(from)
    }

    private func sit(for time: Double) {
        activity = .sitting
        place = Double(Self.seated)
        sittingForwards = true
        elapsed = 0
        sitTime = time
    }

    private func sit(_ dt: Double) {
        let low = Double(Self.seated), high = Double(Self.sitPictures - 1)
        if napRequested && !isHeld {
            // Lying down starts from the first sitting picture.
            place -= dt * Self.lyingRate
            if place <= low {
                napRequested = false
                activity = .lyingDown
                place = 0
            }
            return
        }
        // Forwards and backwards through the last pictures.
        place += dt * Self.sittingRate * (sittingForwards ? 1 : -1)
        if place >= high { (place, sittingForwards) = (high, false) }
        if place <= low { (place, sittingForwards) = (low, true) }

        if isHeld { return }
        if elapsed >= sitTime { leave() }
    }

    private func lieDown(_ pictures: Double) {
        let last = Double(Self.liePictures - 1)
        place = min(last, place + pictures)
        if place >= last { activity = .sleeping }
    }

    private func wakeUp(_ pictures: Double) {
        place -= pictures
        if place <= 0 { sit(for: Self.wakingTime) }
    }

    /// Gets up to walk, usually towards the side with more room.
    private func leave() {
        let right = loops(right: true), left = loops(right: false)
        guard right + left > 0 else {
            sit(for: between(4, 11))
            return
        }
        let goesRight = random() * Double(right + left) < Double(right)
        turnsFirst = goesRight != facingRight
        activity = .gettingUp
    }

    private func getUp(_ pictures: Double) {
        if turnsFirst {
            place = max(Double(Self.seated), place - pictures)
            if place <= Double(Self.seated) {
                turnsFirst = false
                activity = .turning
                place = 0
            }
            return
        }
        // Brisk, so the dog springs up and never seems to walk backwards. It stays in its place until the first step.
        place -= pictures * (place > Double(Self.down) ? 2.2 : 1.5)
        if place <= Double(Self.standing) {
            activity = .steppingOff
            place = 0
        }
    }

    /// The first step, a little faster with every picture.
    private func stepOff(_ pictures: Double) {
        let count = Double(Self.startPictures), next = min(count, place + pictures)
        move(by: (next * next - place * place) / (count * count) * 0.045 * stride)
        place = next
        if place >= count { startWalk() }
    }

    private func turn(_ pictures: Double) {
        place += pictures
        guard place >= Double(Self.turnPictures) else { return }
        // The dog is ahead of the middle of its picture, so the middle moves to its other side.
        x = min(max(turnedX, bounds.lowerBound), bounds.upperBound)
        facingRight.toggle()
        place = Double(Self.seated)
        if isHeld || napRequested { sit(for: between(4, 11)) } else { activity = .gettingUp }
    }

    private func startWalk() {
        activity = .walking
        place = Double(Self.firstWalkPicture)
        walked = 0
        let most = max(1, loops(right: facingRight))
        left = Double(min(most, 2 + Int(random() * 7)) * Self.walkPictures - Self.firstWalkPicture)
        if isHeld || napRequested { shortenWalk(to: 1) }
    }

    private func shortenWalk(to loops: Int) {
        let next = Double(Self.walkPictures) - place
        left = min(left, next + Double(max(0, loops - 1) * Self.walkPictures))
    }

    /// Sits down as soon as it looks natural.
    private func comeToRest() {
        switch activity {
        case .walking: shortenWalk(to: 1)
        case .gettingUp:
            turnsFirst = false
            if place > Double(Self.seated) { place = Double(Self.seated) }
            activity = .sittingDown
        case .wakingUp where napRequested:
            napRequested = false
            activity = .lyingDown
        default: break
        }
    }

    /// The middle of the picture after the dog turns to its other side.
    private var turnedX: Double { x + (facingRight ? 2 : -2) * frontOffset }
    /// Where the dog is when it sits facing the user.
    public var frontX: Double { x + (facingRight ? frontOffset : -frontOffset) }

    /// Walking loops that fit on one side, keeping room to slow down and to turn around at the end.
    private func loops(right: Bool) -> Int {
        let start = right == facingRight ? x : turnedX
        guard bounds.contains(start) else { return 0 }
        let room = (right ? bounds.upperBound - start : start - bounds.lowerBound) - 2 * frontOffset - 0.2 * stride
        return max(0, Int((room / stride).rounded(.down)))
    }
}
