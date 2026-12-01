import Foundation

public enum OperatingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case silent = "Silent"
    case professional = "Professional"
    case companion = "Companion"
    case cinematic = "Cinematic"
    case music = "Music"

    public var id: String { rawValue }

    public var maxCommentsPerHour: Int {
        switch self {
        case .silent: return 1
        case .professional: return 3
        case .companion: return 5
        case .cinematic: return 7
        case .music: return 1
        }
    }

    public var minGapSeconds: TimeInterval {
        switch self {
        case .silent: return 3600
        case .professional: return 1200
        case .companion: return 720
        case .cinematic: return 480
        case .music: return 2700
        }
    }

    public var subtitle: String {
        switch self {
        case .silent: return "0-1 / hr · Suppress chatter"
        case .professional: return "2-3 / hr · Practical & brief"
        case .companion: return "3-5 / hr · Road partner"
        case .cinematic: return "5-7 / hr · Full JARVIS"
        case .music: return "0-1 / hr · Media protected"
        }
    }
}

public enum ModePolicy: String, Codable, Sendable {
    case auto = "Auto"
    case pinned = "Pinned"
}

public enum StoryScenario: String, Codable, CaseIterable, Sendable {
    case coffee = "coffee"
    case nightShift = "night_shift"
    case expedition = "expedition"
    case silentAssistant = "silent_assistant"
    case intelligentMachine = "intelligent_machine"
    case generic = "generic"

    public var displayName: String {
        switch self {
        case .coffee: return "Coffee Mission"
        case .nightShift: return "Night Shift"
        case .expedition: return "Unexpected Expedition"
        case .silentAssistant: return "Silent Assistant"
        case .intelligentMachine: return "Intelligent Machine"
        case .generic: return "Standard Companion"
        }
    }
}
