import Foundation

public enum ConnectionPhase: String, Codable, Sendable {
    case disconnected = "DISCONNECTED"
    case candidate = "CANDIDATE"
    case routeWait = "ROUTE_WAIT"
    case ready = "READY"
    case greeted = "GREETED"
    case active = "ACTIVE"
    case interrupted = "INTERRUPTED"
    case reconnectGrace = "RECONNECT_GRACE"
    case ended = "ENDED"
}

public enum MediaPlaybackClass: String, Codable, Sendable {
    case none = "Quiet"
    case confirmedMusic = "Music"
    case unknownExternalAudio = "External Media"
}

public struct DriverSettings: Codable, Equatable, Sendable {
    public var masterEnabled: Bool = true
    public var modePolicy: ModePolicy = .auto
    public var pinnedMode: OperatingMode = .companion
    public var quietRoutePreference: OperatingMode = .companion
    public var allowCinematicInAuto: Bool = false
    public var greetingsEnabled: Bool = true
    public var commentaryEnabled: Bool = true
    public var mediaOutroEnabled: Bool = true
    public var birthdayEnabled: Bool = true
    public var startupChimeEnabled: Bool = true
    public var debounceSeconds: TimeInterval = 2.0
    public var reconnectGraceSeconds: TimeInterval = 90.0
    public var ownerName: String = "Osama"
    public var birthdayMonth: Int = 5
    public var birthdayDay: Int = 23
    public var enrolledVehicleNames: [String] = ["Ford Fusion", "SYNC", "CarPlay"]

    public init() {}
}

public struct PersistedMemory: Codable, Equatable, Sendable {
    public var hasInitializedOnce: Bool = false
    public var hasConnectedToFusionOnce: Bool = false
    public var totalSessions: Int = 0
    public var lastConnectedUTC: Date?
    public var lastDisconnectedUTC: Date?
    public var dailySessionCount: Int = 0
    public var dailySessionDateKey: String = ""
    public var nightShiftSessionsCount: Int = 0
    public var lastPlayedAtByClipId: [String: Date] = [:]
    public var firedEventKeys: [String: String] = [:] // e.g., "CAL-BDAY": "2026"
    public var lastSpokenClipId: String?
    public var lastSpokenTranscript: String?
    public var lastSpokenAt: Date?

    public init() {}
}
