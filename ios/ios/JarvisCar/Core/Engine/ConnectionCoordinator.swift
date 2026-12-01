import AVFoundation
import Combine
import Foundation
import UIKit

@MainActor
public final class ConnectionCoordinator: ObservableObject {
    @Published public private(set) var phase: ConnectionPhase = .disconnected
    @Published public private(set) var routeLabel: String = "Standby · Not in vehicle"
    @Published public private(set) var effectiveMode: OperatingMode = .companion
    @Published public private(set) var mediaClass: MediaPlaybackClass = .none
    @Published public private(set) var activeScenario: StoryScenario = .generic
    @Published public private(set) var sessionElapsedS: TimeInterval = 0
    @Published public private(set) var lastSpokenText: String = "No voice output yet"
    @Published public private(set) var lastSpokenClipId: String = "—"
    @Published public private(set) var lastSpokenAt: Date?

    public let catalog: AssetCatalog
    public let store: SessionStore
    private let routeMonitor: VehicleRouteMonitor
    private let audioCoordinator: AudioCoordinator
    private let mediaMonitor: MediaContextProvider
    private let callGuard: CallObserverGuard
    private let contextEngine: ContextEngine
    private let scenarioEngine: ScenarioEngine
    private let scheduler: JourneyScheduler
    private let clock: ClockProviding

    private var tickTimer: Timer?
    private var debounceWorkItem: DispatchWorkItem?
    private var sessionConnectedMonotonicStart: TimeInterval?
    private var accumulatedConnectedS: TimeInterval = 0
    private var routeLostAt: Date?
    private var isUninterrupted: Bool = true
    private var dropCountInSession: Int = 0
    private var completedClipIds: Set<String> = []
    private var pendingUtterance: ClipAsset?

    public init(
        catalog: AssetCatalog = AssetCatalog(),
        store: SessionStore = SessionStore(),
        routeMonitor: VehicleRouteMonitor = VehicleRouteMonitor(),
        clock: ClockProviding = SystemClockProvider()
    ) {
        self.catalog = catalog
        self.store = store
        self.routeMonitor = routeMonitor
        self.audioCoordinator = AudioCoordinator(catalog: catalog)
        self.mediaMonitor = MediaContextProvider()
        self.callGuard = CallObserverGuard()
        self.contextEngine = ContextEngine(catalog: catalog, store: store)
        self.scenarioEngine = ScenarioEngine(catalog: catalog)
        self.scheduler = JourneyScheduler()
        self.clock = clock

        self.effectiveMode = contextEngine.effectiveMode(for: .none)
        setupObservers()
        evaluateRouteNow(reason: "init")
    }

    private func setupObservers() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.evaluateRouteNow(reason: "routeChange") }
        }

        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let info = note.userInfo,
                  let typeVal = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeVal) else { return }
            Task { @MainActor in
                if type == .began {
                    self?.audioCoordinator.stopImmediately()
                    if self?.phase == .active || self?.phase == .greeted {
                        self?.phase = .interrupted
                    }
                } else {
                    self?.evaluateRouteNow(reason: "interruptionEnded")
                }
            }
        }

        callGuard.onCallEnded = { [weak self] duration in
            Task { @MainActor in
                self?.handleCallEnded(durationS: duration)
            }
        }
    }

    public func triggerCandidateFromShortcut() {
        guard store.settings.masterEnabled else { return }
        if phase == .disconnected || phase == .ended {
            phase = .candidate
        }
        evaluateRouteNow(reason: "shortcutConnect")
    }

    public func handleDisconnectFromShortcut() {
        endSessionSilently()
    }

    public func evaluateRouteNow(reason: String) {
        guard store.settings.masterEnabled else {
            audioCoordinator.stopImmediately()
            phase = .disconnected
            routeLabel = "Paused by user"
            return
        }

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        let eligibility = routeMonitor.evaluate(enrolledNames: store.settings.enrolledVehicleNames)
        if eligibility.isTrustedVehicleRoute {
            routeLabel = eligibility.displayLabel
            scheduleReadyDebounce()
        } else {
            debounceWorkItem?.cancel()
            audioCoordinator.stopImmediately()
            routeLabel = eligibility.displayLabel
            if phase == .active || phase == .greeted || phase == .interrupted {
                handleRouteLost()
            } else {
                phase = .disconnected
            }
        }
    }

    private func scheduleReadyDebounce() {
        debounceWorkItem?.cancel()
        if phase == .disconnected || phase == .ended || phase == .candidate {
            phase = .routeWait
        }
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.confirmRouteAndActivate() }
        }
        debounceWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + store.settings.debounceSeconds, execute: item)
    }

    private func confirmRouteAndActivate() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        let eligibility = routeMonitor.evaluate(enrolledNames: store.settings.enrolledVehicleNames)
        guard eligibility.isTrustedVehicleRoute else {
            phase = .disconnected
            return
        }

        let now = clock.now
        if phase == .reconnectGrace, let lostAt = routeLostAt {
            let gap = now.timeIntervalSince(lostAt)
            routeLostAt = nil
            sessionConnectedMonotonicStart = clock.monotonicSeconds
            phase = .active
            startTickTimer()
            if gap <= store.settings.reconnectGraceSeconds {
                if dropCountInSession >= 3, let c = catalog.clip(id: "NET-FLAKY") {
                    speakIfSafe(c, isGreeting: false, isDiscretionary: false)
                } else if gap >= 15, let c = catalog.clip(id: "NET-REC-SEC") ?? catalog.clip(id: "NET-ALT") {
                    speakIfSafe(c, isGreeting: false, isDiscretionary: false)
                }
                return
            }
        }

        // New logical session
        phase = .ready
        let prevDisconnect = store.memory.lastDisconnectedUTC
        let gap = prevDisconnect.map { now.timeIntervalSince($0) }
        isUninterrupted = true
        dropCountInSession = 0
        accumulatedConnectedS = 0
        completedClipIds.removeAll()
        scheduler.reset()
        sessionConnectedMonotonicStart = clock.monotonicSeconds

        let mClass = mediaMonitor.currentInstantSample()
        mediaClass = mClass
        effectiveMode = contextEngine.effectiveMode(for: mClass)

        let hour = Calendar.current.component(.hour, from: now)
        activeScenario = scenarioEngine.selectScenario(
            localHour: hour,
            effectiveMode: effectiveMode,
            nightShiftHistoryCount: store.memory.nightShiftSessionsCount
        )

        recordNewSessionInMemory(now: now, hour: hour)
        startTickTimer()

        if store.settings.greetingsEnabled && effectiveMode != .silent {
            if let greeting = contextEngine.selectGreeting(now: now, disconnectGapSeconds: gap, scenario: activeScenario) {
                speakIfSafe(greeting, isGreeting: true, isDiscretionary: false)
            }
        }
        phase = .greeted
    }

    private func handleRouteLost() {
        audioCoordinator.stopImmediately()
        if let start = sessionConnectedMonotonicStart {
            accumulatedConnectedS += max(0, clock.monotonicSeconds - start)
            sessionConnectedMonotonicStart = nil
        }
        routeLostAt = clock.now
        isUninterrupted = false
        dropCountInSession += 1
        phase = .reconnectGrace
        store.updateMemory { $0.lastDisconnectedUTC = clock.now }
    }

    public func endSessionSilently() {
        debounceWorkItem?.cancel()
        audioCoordinator.stopImmediately()
        tickTimer?.invalidate()
        tickTimer = nil
        sessionConnectedMonotonicStart = nil
        phase = .ended
        store.updateMemory { $0.lastDisconnectedUTC = clock.now }
    }

    public func playParkedPreview(clip: ClipAsset) {
        audioCoordinator.playParkedPreview(clip: clip) { [weak self] ok in
            Task { @MainActor in
                if ok {
                    self?.lastSpokenClipId = clip.id
                    self?.lastSpokenText = clip.transcript
                    self?.lastSpokenAt = Date()
                }
            }
        }
    }

    public func refreshMode() {
        effectiveMode = contextEngine.effectiveMode(for: mediaClass)
    }

    private func startTickTimer() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.onTick() }
        }
    }

    private func onTick() {
        guard phase == .greeted || phase == .active else { return }
        phase = .active
        let now = clock.now
        if let start = sessionConnectedMonotonicStart {
            sessionElapsedS = accumulatedConnectedS + max(0, clock.monotonicSeconds - start)
        }
        mediaClass = mediaMonitor.evaluate(now: now)
        effectiveMode = contextEngine.effectiveMode(for: mediaClass)

        guard scheduler.canSpeakDiscretionary(now: now, mode: effectiveMode) else { return }
        let input = ContextEvaluationInput(
            now: now,
            elapsedConnectedS: sessionElapsedS,
            effectiveMode: effectiveMode,
            scenario: activeScenario,
            isUninterruptedConnection: isUninterrupted,
            completedClipIdsInSession: completedClipIds,
            isBatteryUnplugged: UIDevice.current.batteryState == .unplugged,
            batteryPercent: UIDevice.current.batteryLevel >= 0 ? Int(UIDevice.current.batteryLevel * 100) : nil,
            mediaClass: mediaClass
        )
        if let candidate = contextEngine.selectDiscretionaryCandidate(input: input) {
            speakIfSafe(candidate, isGreeting: false, isDiscretionary: true)
        }
    }

    private func handleCallEnded(durationS: TimeInterval) {
        guard phase == .active || phase == .interrupted else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            guard let self else { return }
            let id = durationS >= 180 ? "CALL-END-L" : "CALL-END-S"
            if let c = self.catalog.clip(id: id) {
                self.speakIfSafe(c, isGreeting: false, isDiscretionary: false)
            }
        }
    }

    private func speakIfSafe(_ clip: ClipAsset, isGreeting: Bool, isDiscretionary: Bool) {
        guard !callGuard.isOnCall else { return }
        guard pendingUtterance == nil else { return }
        guard routeMonitor.evaluate(enrolledNames: store.settings.enrolledVehicleNames).isTrustedVehicleRoute else { return }

        pendingUtterance = clip
        let useChime = isGreeting && store.settings.startupChimeEnabled
        let wasConfirmedMusic = (mediaClass == .confirmedMusic)
        let now = clock.now

        audioCoordinator.play(clip: clip, withStartupChime: useChime) { [weak self] ok in
            Task { @MainActor in
                guard let self else { return }
                self.pendingUtterance = nil
                guard ok else { return }
                self.completedClipIds.insert(clip.id)
                self.lastSpokenClipId = clip.id
                self.lastSpokenText = clip.transcript
                self.lastSpokenAt = now
                if isDiscretionary {
                    self.scheduler.recordDiscretionarySpoken(at: now)
                }
                self.store.updateMemory { m in
                    m.lastPlayedAtByClipId[clip.id] = now
                    m.lastSpokenClipId = clip.id
                    m.lastSpokenTranscript = clip.transcript
                    m.lastSpokenAt = now
                }
                if wasConfirmedMusic, let outro = self.contextEngine.selectMediaOutro(now: now) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        self.speakIfSafe(outro, isGreeting: false, isDiscretionary: false)
                    }
                }
            }
        }
    }

    private func recordNewSessionInMemory(now: Date, hour: Int) {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day], from: now)
        let dayKey = String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
        store.updateMemory { m in
            m.hasInitializedOnce = true
            m.hasConnectedToFusionOnce = true
            m.totalSessions += 1
            m.lastConnectedUTC = now
            if m.dailySessionDateKey == dayKey {
                m.dailySessionCount += 1
            } else {
                m.dailySessionDateKey = dayKey
                m.dailySessionCount = 1
            }
            if hour >= 19 || hour < 4 {
                m.nightShiftSessionsCount += 1
            }
        }
    }
}
