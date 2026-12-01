import AppIntents
import Foundation

public struct StartVehicleSessionIntent: AppIntent {
    public static var title: LocalizedStringResource = "Start J.A.R.V.I.S. Vehicle Session"
    public static var description = IntentDescription("Evaluates trusted vehicle audio route and starts a J.A.R.V.I.S. driving session.")
    public static var openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        JarvisAppRuntime.shared.coordinator.triggerCandidateFromShortcut()
        try? await Task.sleep(nanoseconds: 5_000_000_000)
        return .result()
    }
}

public struct EndVehicleSessionIntent: AppIntent {
    public static var title: LocalizedStringResource = "End J.A.R.V.I.S. Vehicle Session"
    public static var description = IntentDescription("Cleanly closes the active J.A.R.V.I.S. session and records disconnect time.")
    public static var openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        JarvisAppRuntime.shared.coordinator.handleDisconnectFromShortcut()
        return .result()
    }
}

public struct PauseResumeJarvisIntent: AppIntent {
    public static var title: LocalizedStringResource = "Pause or Resume J.A.R.V.I.S."
    public static var openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        let coord = JarvisAppRuntime.shared.coordinator
        coord.store.updateSettings { $0.masterEnabled.toggle() }
        coord.evaluateRouteNow(reason: "intentToggle")
        return .result()
    }
}

public struct SetModeIntent: AppIntent {
    public static var title: LocalizedStringResource = "Set J.A.R.V.I.S. Mode"
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "Use Auto Mode")
    public var useAuto: Bool

    @Parameter(title: "Pinned Mode")
    public var modeName: String

    public init() {
        self.useAuto = true
        self.modeName = OperatingMode.companion.rawValue
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        let coord = JarvisAppRuntime.shared.coordinator
        coord.store.updateSettings { s in
            if useAuto {
                s.modePolicy = .auto
            } else if let m = OperatingMode(rawValue: modeName) {
                s.modePolicy = .pinned
                s.pinnedMode = m
            }
        }
        coord.refreshMode()
        return .result()
    }
}

public struct JarvisShortcutsProvider: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartVehicleSessionIntent(),
            phrases: ["Start \(.applicationName) session"],
            shortTitle: "Start Session",
            systemImageName: "car.fill"
        )
        AppShortcut(
            intent: EndVehicleSessionIntent(),
            phrases: ["End \(.applicationName) session"],
            shortTitle: "End Session",
            systemImageName: "car.circle"
        )
    }
}
