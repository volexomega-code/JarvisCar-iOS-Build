import Foundation

public protocol ClockProviding: Sendable {
    var now: Date { get }
    var monotonicSeconds: TimeInterval { get }
}

public struct SystemClockProvider: ClockProviding {
    public init() {}
    public var now: Date { Date() }
    public var monotonicSeconds: TimeInterval { ProcessInfo.processInfo.systemUptime }
}

public protocol RandomProviding: Sendable {
    func nextUnit() -> Double
    func nextInt(in range: ClosedRange<Int>) -> Int
}

public struct SystemRandomProvider: RandomProviding {
    public init() {}
    public func nextUnit() -> Double { Double.random(in: 0..<1) }
    public func nextInt(in range: ClosedRange<Int>) -> Int { Int.random(in: range) }
}

public final class ScenarioEngine: @unchecked Sendable {
    private let catalog: AssetCatalog
    private let rng: RandomProviding

    public init(catalog: AssetCatalog, rng: RandomProviding = SystemRandomProvider()) {
        self.catalog = catalog
        self.rng = rng
    }

    public func selectScenario(
        localHour: Int,
        effectiveMode: OperatingMode,
        nightShiftHistoryCount: Int
    ) -> StoryScenario {
        if effectiveMode == .silent {
            return .silentAssistant
        }
        var candidates: [StoryScenario] = [.generic]
        if (5...11).contains(localHour) {
            candidates.append(.coffee)
        }
        if localHour >= 19 || localHour < 4 {
            candidates.append(.nightShift)
        }
        if (11...18).contains(localHour) {
            candidates.append(.expedition)
        }
        if effectiveMode == .cinematic {
            candidates.append(.intelligentMachine)
        } else if effectiveMode == .professional {
            candidates.append(.silentAssistant)
        }
        if nightShiftHistoryCount > 0 && (localHour >= 19 || localHour < 4) {
            return .nightShift
        }
        let nonGeneric = candidates.filter { $0 != .generic }
        guard !nonGeneric.isEmpty else { return .generic }
        let idx = rng.nextInt(in: 0...(nonGeneric.count - 1))
        return nonGeneric[idx]
    }
}
