import Foundation

/// Runs the dog's behaviour quickly without a screen. Returns the problems found.
/// Apple's command line tools have no XCTest, so `Goldie --self-test` runs this instead.
public func runSelfTest() -> [String] {
    var problems: [String] = []
    func check(_ ok: Bool, _ message: String) { if !ok { problems.append(message) } }

    var seed: UInt64 = 42
    func random() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 33) / Double(1 << 31)
    }
    let dt = 1.0 / 30
    func run(_ brain: DogBrain, _ seconds: Double, idle: Double = 0, each: () -> Void = {}) {
        for _ in 0..<Int(seconds / dt) { brain.update(dt: dt, idleSeconds: idle); each() }
    }

    let brain = DogBrain(x: 500, bounds: 130...1300, stride: 55, random: random)
    var seen = Set<Pose>(), low = brain.x, high = brain.x, walking = 0.0, sitting = 0.0
    run(brain, 3600) {
        seen.insert(brain.pose); low = min(low, brain.x); high = max(high, brain.x)
        if brain.activity == .walking { walking += dt }
        if brain.activity == .sitting { sitting += dt }
    }
    check(low >= 130 && high <= 1300, "left the screen: \(low)...\(high)")
    check(high - low > 800, "hardly explored the screen: \(low)...\(high)")
    check(seen == [.stand, .walk1, .walk2, .sitSide, .sitFront], "unexpected poses: \(seen)")

    check(walking > 900 && sitting > 900, "walked \(Int(walking / 36))% and sat \(Int(sitting / 36))% of the time")

    run(brain, 30, idle: 119)
    check(brain.pose != .sleep, "fell asleep before 2 idle minutes")
    run(brain, 30, idle: 121)
    check(brain.pose == .sleep, "did not fall asleep after 2 idle minutes")
    run(brain, 5)
    check(brain.pose != .sleep, "did not wake when input came back")

    brain.nap()
    run(brain, 30)
    check(brain.pose == .sleep, "nap did not start, or ended by itself")
    brain.wake()
    run(brain, 5)
    check(brain.pose != .sleep, "wake up did not work")

    brain.nap()
    run(brain, 30)
    brain.hold(.happy)
    let heldAt = brain.x
    run(brain, 60, idle: 301)
    check(brain.pose == .happy && brain.x == heldAt, "did not hold still when called")
    brain.release()
    run(brain, 300)
    check(!brain.isHeld && brain.x != heldAt, "did not walk off after being released")

    brain.setBounds(130...400)
    run(brain, 600) { if brain.x > 400 { problems.append("outside a smaller screen") } }
    brain.setBounds(130...150)
    run(brain, 120)
    check((130...150).contains(brain.x), "outside a tiny area")
    problems += testReminders()
    return problems
}

private func testReminders() -> [String] {
    var problems: [String] = []
    func check(_ ok: Bool, _ message: String) { if !ok { problems.append(message) } }

    let clock = ReminderClock(water: 45 * 60, rest: 45 * 60)
    func run(_ minutes: Int, idle: Double = 0) { for _ in 0..<(minutes * 60) { clock.update(dt: 1, idleSeconds: idle) } }
    run(44)
    check(clock.takeDue() == nil, "reminded too early")
    run(1)
    check(clock.takeDue() == .both, "two reminders due together were not joined")
    check(clock.takeDue() == nil, "reminded twice")
    clock.rest = 60 * 60
    run(45)
    check(clock.takeDue() == .water, "no water reminder")
    run(15)
    check(clock.takeDue() == .rest, "no break reminder")
    run(20)
    run(10, idle: 301)
    run(45)
    check(clock.takeDue() == .water, "time away did not count as a break, or water was missed")
    clock.water = 0
    clock.rest = 0
    run(300)
    check(clock.takeDue() == nil, "reminded while turned off")
    return problems
}
