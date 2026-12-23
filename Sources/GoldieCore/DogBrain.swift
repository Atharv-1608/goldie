import Foundation

public enum Pose: String, CaseIterable {
    case stand, walk1, walk2, sitSide, sitFront, happy, sleep
}

/// Decides what the dog does and where it is. No drawing and no AppKit here.
public final class DogBrain {
    public enum Activity: Equatable {
        case standing, walking, changing, sitting, sleeping
    }

    private struct Step {
        var activity: Activity
        var pose: Pose
        var duration: Double
    }

    public static let stepDuration = 0.48

    /// Horizontal centre of the dog, in points.
    public private(set) var x: Double
    public private(set) var facingRight = true
    public private(set) var activity: Activity = .standing
    public private(set) var pose: Pose = .stand
    /// How far through the current walking step the dog is, from 0 to 1.
    public private(set) var stepProgress = 0.0

    /// Seconds without keyboard or mouse input before the dog falls asleep.
    public var sleepAfter: Double = 120
    /// Points covered by one step. Must match the drawn size so paws don't slide.
    public var stride: Double

    public var isNapping: Bool { napRequested || napping }

    /// True while the dog has been called over to show something.
    public private(set) var isHeld = false

    private var bounds: ClosedRange<Double>
    private var queue: [Step] = []
    private var elapsed = 0.0
    private var current = Step(activity: .standing, pose: .stand, duration: 1.5)
    private var stepsLeft = 0
    private var napRequested = false
    private var napping = false
    private var napIsManual = false
    private var random: () -> Double

    public init(x: Double, bounds: ClosedRange<Double>, stride: Double,
                random: @escaping () -> Double = { Double.random(in: 0..<1) }) {
        self.bounds = bounds
        self.stride = stride
        self.random = random
        self.x = min(max(x, bounds.lowerBound), bounds.upperBound)
    }

    public func setBounds(_ new: ClosedRange<Double>) {
        bounds = new
        x = min(max(x, new.lowerBound), new.upperBound)
        // A walk planned for the old screen size could run off the new one.
        stepsLeft = min(stepsLeft, stepsAvailable(right: facingRight))
        if activity == .walking && stepsLeft == 0 { begin(.init(activity: .standing, pose: .stand, duration: 1)) }
    }

    public func nap() {
        guard !isNapping && !isHeld else { return }
        napRequested = true
        napIsManual = true
    }

    public func wake() {
        napRequested = false
        guard napping else { return }
        napping = false
        begin(.init(activity: .changing, pose: .sitSide, duration: 0.9))
        queue = [.init(activity: .standing, pose: .stand, duration: between(1, 2))]
    }

    /// Makes the dog sit facing the user in the given pose until `release()`.
    public func hold(_ pose: Pose) {
        napRequested = false
        napping = false
        let step = Step(activity: .sitting, pose: pose, duration: .infinity)
        if isHeld && queue.isEmpty {
            begin(step)
        } else {
            begin(.init(activity: .changing, pose: .sitSide, duration: 0.3))
            queue = [step]
        }
        isHeld = true
    }

    public func release() {
        guard isHeld else { return }
        isHeld = false
        begin(.init(activity: .changing, pose: .sitSide, duration: 0.5))
        queue = []
    }

    public func update(dt: Double, idleSeconds: Double) {
        if isHeld {
            // Stay put until released.
        } else if idleSeconds >= sleepAfter && !isNapping {
            napRequested = true
            napIsManual = false
        } else if idleSeconds < 2 && isNapping && !napIsManual {
            wake()
        }

        elapsed += dt
        if activity == .walking {
            walk(dt)
        } else {
            if napRequested && activity != .changing { fallAsleep() }
            if elapsed >= current.duration { next() }
        }
    }

    // MARK: - Private

    private func between(_ low: Double, _ high: Double) -> Double { low + (high - low) * random() }

    private func begin(_ step: Step) {
        current = step
        activity = step.activity
        pose = step.pose
        elapsed = 0
        stepProgress = 0
    }

    private func fallAsleep() {
        napRequested = false
        napping = true
        begin(.init(activity: .changing, pose: .sitSide, duration: 0.9))
        queue = [.init(activity: .sleeping, pose: .sleep, duration: .infinity)]
    }

    private func next() {
        if !queue.isEmpty {
            begin(queue.removeFirst())
            return
        }
        guard activity == .standing else {
            begin(.init(activity: .standing, pose: .stand, duration: between(0.5, 1.5)))
            return
        }
        if random() < 0.6 && startWalk() { return }
        begin(.init(activity: .changing, pose: .sitSide, duration: 0.5))
        queue = [
            .init(activity: .sitting, pose: .sitFront, duration: between(8, 25)),
            .init(activity: .changing, pose: .sitSide, duration: 0.5),
        ]
    }

    private func stepsAvailable(right: Bool) -> Int {
        let room = right ? bounds.upperBound - x : x - bounds.lowerBound
        return max(0, Int((room / stride).rounded(.down)))
    }

    private func startWalk() -> Bool {
        let right = stepsAvailable(right: true), left = stepsAvailable(right: false)
        guard max(right, left) >= 2 else { return false }
        // Prefer the side with more room, so the dog doesn't linger at an edge.
        facingRight = random() < Double(right) / Double(right + left)
        if (facingRight ? right : left) < 2 { facingRight.toggle() }
        let available = facingRight ? right : left
        stepsLeft = min(available, 6 + Int(random() * 20))
        begin(.init(activity: .walking, pose: .walk1, duration: .infinity))
        return true
    }

    private func walk(_ dt: Double) {
        // Never move past the end of the current step in one update.
        let advance = min(dt / Self.stepDuration, 1 - stepProgress)
        stepProgress += advance
        x += (facingRight ? 1 : -1) * stride * advance
        x = min(max(x, bounds.lowerBound), bounds.upperBound)
        guard stepProgress >= 1 - 1e-9 else { return }
        stepsLeft -= 1
        stepProgress = 0
        if stepsLeft <= 0 || napRequested {
            begin(.init(activity: .standing, pose: .stand, duration: between(0.5, 1.5)))
        } else {
            pose = pose == .walk1 ? .walk2 : .walk1
        }
    }
}
