import Foundation

public struct ContextEvaluationInput: Sendable {
    public let now: Date
    public let elapsedConnectedS: TimeInterval
    public let effectiveMode: OperatingMode
    public let scenario: StoryScenario
    public let isUninterruptedConnection: Bool
    public let completedClipIdsInSession: Set<String>
    public let isBatteryUnplugged: Bool
    public let batteryPercent: Int?
    public let mediaClass: MediaPlaybackClass

    public init(
        now: Date,
        elapsedConnectedS: TimeInterval,
        effectiveMode: OperatingMode,
        scenario: StoryScenario,
        isUninterruptedConnection: Bool,
        completedClipIdsInSession: Set<String>,
        isBatteryUnplugged: Bool,
        batteryPercent: Int?,
        mediaClass: MediaPlaybackClass
    ) {
        self.now = now
        self.elapsedConnectedS = elapsedConnectedS
        self.effectiveMode = effectiveMode
        self.scenario = scenario
        self.isUninterruptedConnection = isUninterruptedConnection
        self.completedClipIdsInSession = completedClipIdsInSession
        self.isBatteryUnplugged = isBatteryUnplugged
        self.batteryPercent = batteryPercent
        self.mediaClass = mediaClass
    }
}

public final class ContextEngine: @unchecked Sendable {
    private let catalog: AssetCatalog
    private let store: SessionStore
    private let rng: RandomProviding
    private let calendar: Calendar

    public init(
        catalog: AssetCatalog,
        store: SessionStore,
        rng: RandomProviding = SystemRandomProvider(),
        calendar: Calendar = .current
    ) {
        self.catalog = catalog
        self.store = store
        self.rng = rng
        self.calendar = calendar
    }

    public func effectiveMode(for mediaClass: MediaPlaybackClass) -> OperatingMode {
        let s = store.settings
        if s.modePolicy == .pinned {
            return s.pinnedMode
        }
        switch mediaClass {
        case .confirmedMusic:
            return .music
        case .unknownExternalAudio:
            return .silent
        case .none:
            if s.quietRoutePreference == .cinematic && !s.allowCinematicInAuto {
                return .companion
            }
            return s.quietRoutePreference
        }
    }

    public func selectGreeting(
        now: Date,
        disconnectGapSeconds: TimeInterval?,
        scenario: StoryScenario
    ) -> ClipAsset? {
        let mem = store.memory
        let set = store.settings

        // 1. First-ever initialization
        if !mem.hasInitializedOnce, let c = catalog.clip(id: "CON-FIRST2") {
            return c
        }
        if !mem.hasConnectedToFusionOnce, let c = catalog.clip(id: "CON-FIRST") {
            return c
        }

        // 2. Long absence
        if let gap = disconnectGapSeconds {
            if gap >= 2_592_000, let c = catalog.clip(id: "ABS-30D") { return c }
            if gap >= 604_800, let c = pickAvailable(["ABS-7D", "ABS-7D-ALT"]) { return c }
            if gap >= 172_800, let c = catalog.clip(id: "ABS-2D") { return c }
        }

        // 3. Calendar special day (once per day/year)
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .weekday], from: now)
        let yearStr = "\(comps.year ?? 0)"
        if set.birthdayEnabled, comps.month == set.birthdayMonth, comps.day == set.birthdayDay,
           mem.firedEventKeys["CAL-BDAY"] != yearStr, let c = catalog.clip(id: "CAL-BDAY") {
            return c
        }
        if comps.month == 1, comps.day == 1,
           mem.firedEventKeys["CAL-NY"] != yearStr, let c = catalog.clip(id: "CAL-NY") {
            return c
        }
        let monthKey = String(format: "%04d-%02d", comps.year ?? 0, comps.month ?? 0)
        if comps.day == 1, mem.firedEventKeys["CAL-MONTH"] != monthKey,
           let c = catalog.clip(id: "CAL-MONTH") {
            return c
        }
        let dayKey = String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
        if comps.weekday == 6, let h = comps.hour, (5..<12).contains(h),
           mem.firedEventKeys["CAL-FRI"] != dayKey, let c = catalog.clip(id: "CAL-FRI") {
            return c
        }

        // 4. Low battery on connect
        // Handled when battery <= 20% and unplugged via caller if needed; fallback below.

        // 5. Short gap / return
        if let gap = disconnectGapSeconds {
            if gap >= 90 && gap < 420, let c = pickAvailable(["RET-5M", "RET-SHORT-ALT"]) { return c }
            if gap >= 420 && gap < 1200, let c = catalog.clip(id: "RET-15M") { return c }
            if gap >= 1200 && gap < 2700, let c = catalog.clip(id: "RET-30M") { return c }
            if gap >= 2700 && gap < 5400, let c = catalog.clip(id: "RET-60M") { return c }
        }

        // 6. Multi-trip today
        let todayCount = mem.dailySessionDateKey == dayKey ? mem.dailySessionCount + 1 : 1
        if todayCount >= 5, let c = catalog.clip(id: "TRP-05") { return c }
        if todayCount == 3, let c = catalog.clip(id: "TRP-03") { return c }
        if todayCount == 2, let c = pickAvailable(["TRP-02", "TRP-02-ALT"]) { return c }

        // 7. Scenario-opening line (half the time in Companion/Cinematic)
        if let scnOpen = scenarioOpeningClip(scenario: scenario), rng.nextUnit() < 0.45 {
            return scnOpen
        }

        // 8. Hour-of-day or general connection greeting
        let hour = comps.hour ?? 12
        let todIds = timeGreetingIds(forHour: hour)
        let poolIds = todIds + ["CON-SIG", "CON-001", "CON-003", "CON-004", "CON-005", "CON-007", "CON-008", "CON-009", "CON-010", "CON-011", "CON-012"]
        let nonRepeating = poolIds.filter { $0 != mem.lastSpokenClipId }
        return pickAvailable(nonRepeating.isEmpty ? poolIds : nonRepeating)
    }

    public func selectDiscretionaryCandidate(input: ContextEvaluationInput) -> ClipAsset? {
        guard store.settings.commentaryEnabled else { return nil }
        guard input.effectiveMode != .silent && input.effectiveMode != .music else { return nil }

        // Check scenario milestones first (respecting prerequisites & uninterrupted requirement)
        let scenarioClips = catalog.approvedClips.filter { clip in
            clip.event == "scenario_milestone"
                && clip.scenario == input.scenario.rawValue
                && isEligible(clip: clip, input: input)
        }.sorted { $0.priority > $1.priority }

        if let bestScenario = scenarioClips.first {
            return bestScenario
        }

        // Check real-time clock events (60s window, skip if music/unknown media)
        if input.mediaClass == .none {
            let comps = calendar.dateComponents([.hour, .minute], from: input.now)
            let hhmm = String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
            let clockClip = catalog.approvedClips.first { clip in
                clip.event == "clock"
                    && (clip.localTimeRange?.hasPrefix(hhmm) == true)
                    && isEligible(clip: clip, input: input)
            }
            if let clockClip { return clockClip }
        }

        // Generic journey / timeline milestones
        let journeyClips = catalog.approvedClips.filter { clip in
            (clip.event == "journey" || clip.event == "timeline")
                && isEligible(clip: clip, input: input)
        }.sorted { $0.priority > $1.priority }

        return journeyClips.first
    }

    public func selectMediaOutro(now: Date) -> ClipAsset? {
        guard store.settings.mediaOutroEnabled else { return nil }
        let mem = store.memory
        let outros = catalog.approvedClips.filter { $0.isMediaOutro }
        guard !outros.isEmpty else { return nil }
        for o in outros {
            if let last = mem.lastPlayedAtByClipId[o.id], now.timeIntervalSince(last) < Double(o.cooldownS) {
                return nil
            }
        }
        // 25% initial probability
        guard rng.nextUnit() < 0.25 else { return nil }
        let idx = rng.nextInt(in: 0...(outros.count - 1))
        return outros[idx]
    }

    private func isEligible(clip: ClipAsset, input: ContextEvaluationInput) -> Bool {
        let elapsed = Int(input.elapsedConnectedS)
        guard elapsed >= clip.minElapsedS else { return false }
        if let maxS = clip.maxElapsedS, elapsed > maxS { return false }
        if clip.requires.contains("uninterrupted_connection") && !input.isUninterruptedConnection {
            return false
        }
        if clip.requires.contains("prior_night_session") && store.memory.nightShiftSessionsCount == 0 {
            return false
        }
        for req in clip.prerequisiteClipIds {
            if !input.completedClipIdsInSession.contains(req) { return false }
        }
        if input.completedClipIdsInSession.contains(clip.id) { return false }
        if let last = store.memory.lastPlayedAtByClipId[clip.id],
           input.now.timeIntervalSince(last) < Double(clip.cooldownS) {
            return false
        }
        return true
    }

    private func scenarioOpeningClip(scenario: StoryScenario) -> ClipAsset? {
        switch scenario {
        case .coffee: return catalog.clip(id: "SCN-A-000")
        case .nightShift: return catalog.clip(id: "SCN-B-000")
        case .expedition: return catalog.clip(id: "SCN-C-000")
        case .silentAssistant: return catalog.clip(id: "SCN-D-000")
        case .intelligentMachine: return catalog.clip(id: "SCN-E-000")
        case .generic: return nil
        }
    }

    private func timeGreetingIds(forHour hour: Int) -> [String] {
        switch hour {
        case 0..<3: return ["TOD-00-03", "TOD-MID"]
        case 3..<5: return ["TOD-03-05", "TOD-MID"]
        case 5..<7: return ["TOD-05-07", "TOD-EARLY"]
        case 7..<9: return ["TOD-07-09", "TOD-MORN"]
        case 9..<12: return ["TOD-09-12", "TOD-MORN"]
        case 12..<15: return ["TOD-12-15"]
        case 15..<17: return ["TOD-15-17"]
        case 17..<19: return ["TOD-17-19"]
        case 19..<22: return ["TOD-19-22", "TOD-NIGHT"]
        default: return ["TOD-22-24", "TOD-NIGHT"]
        }
    }

    private func pickAvailable(_ ids: [String]) -> ClipAsset? {
        let available = ids.compactMap { catalog.clip(id: $0) }
        guard !available.isEmpty else { return nil }
        let idx = rng.nextInt(in: 0...(available.count - 1))
        return available[idx]
    }
}
