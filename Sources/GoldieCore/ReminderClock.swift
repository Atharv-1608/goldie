import Foundation

public enum Reminder { case water, rest, both }

/// Counts time at the Mac. Being away counts as a break.
public final class ReminderClock {
    /// Seconds between reminders. 0 turns a reminder off.
    public var water: Double
    public var rest: Double
    private var sinceWater = 0.0
    private var sinceRest = 0.0

    public init(water: Double, rest: Double) {
        self.water = water
        self.rest = rest
    }

    public func update(dt: Double, idleSeconds: Double) {
        if idleSeconds >= 300 {
            sinceRest = 0
        } else if idleSeconds < 120 {
            sinceWater += dt
            sinceRest += dt
        }
    }

    /// The reminder that is due, if any. Taking it starts its count again.
    public func takeDue() -> Reminder? {
        let waterIsDue = water > 0 && sinceWater >= water
        let restIsDue = rest > 0 && sinceRest >= rest
        if waterIsDue { sinceWater = 0 }
        if restIsDue { sinceRest = 0 }
        if waterIsDue && restIsDue { return .both }
        return waterIsDue ? .water : restIsDue ? .rest : nil
    }

    /// Starts both counts again, for example after a reminder's time was changed.
    public func restart() {
        sinceWater = 0
        sinceRest = 0
    }
}
