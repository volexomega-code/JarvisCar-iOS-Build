import Foundation

public final class JourneyScheduler: @unchecked Sendable {
    private var discretionaryTimestamps: [Date] = []
    private var lastDiscretionaryAt: Date?
    private var nextAllowedAt: Date?
    private let rng: RandomProviding

    public init(rng: RandomProviding = SystemRandomProvider()) {
        self.rng = rng
    }

    public func reset() {
        discretionaryTimestamps.removeAll()
        lastDiscretionaryAt = nil
        nextAllowedAt = nil
    }

    public func canSpeakDiscretionary(now: Date, mode: OperatingMode) -> Bool {
        if mode == .silent || mode == .music {
            return false
        }
        // Rolling 60-minute cap
        let windowStart = now.addingTimeInterval(-3600)
        discretionaryTimestamps.removeAll { $0 < windowStart }
        if discretionaryTimestamps.count >= mode.maxCommentsPerHour {
            return false
        }
        if let last = lastDiscretionaryAt, now.timeIntervalSince(last) < mode.minGapSeconds {
            return false
        }
        if let nextAt = nextAllowedAt, now < nextAt {
            return false
        }
        return true
    }

    public func recordDiscretionarySpoken(at now: Date) {
        discretionaryTimestamps.append(now)
        lastDiscretionaryAt = now
        // Add 30..120s natural jitter before next evaluation can fire
        let jitter = TimeInterval(rng.nextInt(in: 30...120))
        nextAllowedAt = now.addingTimeInterval(jitter)
    }

    public func currentHourlyCount(now: Date) -> Int {
        let windowStart = now.addingTimeInterval(-3600)
        discretionaryTimestamps.removeAll { $0 < windowStart }
        return discretionaryTimestamps.count
    }
}
