import Foundation

public enum ReviewStatus: String, Codable, Sendable {
    case approved
    case quarantined
    case duplicateSkipped = "duplicate_skipped"
    case needsReview = "needs_review"
}

public enum SafetyClass: String, Codable, Sendable {
    case normal
    case essential
    case critical
}

public struct ClipAsset: Codable, Identifiable, Equatable, Sendable {
    public let schemaVersion: String
    public let id: String
    public let sourceSha256: String
    public let sourcePath: String
    public let assetPath: String
    public let locale: String
    public let transcript: String
    public let event: String
    public let scenario: String
    public let variantGroup: String?
    public let priority: Int
    public let durationMs: Int
    public let minElapsedS: Int
    public let maxElapsedS: Int?
    public let expiryS: Int?
    public let localTimeRange: String?
    public let datePredicate: String?
    public let tripCountPredicate: String?
    public let disconnectIntervalS: String?
    public let requires: [String]
    public let cooldownS: Int
    public let prerequisiteClipIds: [String]
    public let isMediaOutro: Bool
    public let safetyClass: SafetyClass
    public let transcriptionConfidence: Double?
    public let reviewStatus: ReviewStatus
    public let matchScore: Double?

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case id
        case sourceSha256 = "source_sha256"
        case sourcePath = "source_path"
        case assetPath = "asset_path"
        case locale
        case transcript
        case event
        case scenario
        case variantGroup = "variant_group"
        case priority
        case durationMs = "duration_ms"
        case minElapsedS = "min_elapsed_s"
        case maxElapsedS = "max_elapsed_s"
        case expiryS = "expiry_s"
        case localTimeRange = "local_time_range"
        case datePredicate = "date_predicate"
        case tripCountPredicate = "trip_count_predicate"
        case disconnectIntervalS = "disconnect_interval_s"
        case requires
        case cooldownS = "cooldown_s"
        case prerequisiteClipIds = "prerequisite_clip_ids"
        case isMediaOutro = "is_media_outro"
        case safetyClass = "safety_class"
        case transcriptionConfidence = "transcription_confidence"
        case reviewStatus = "review_status"
        case matchScore = "match_score"
    }
}

public struct AssetManifest: Codable, Sendable {
    public let schemaVersion: String
    public let totalSourceFiles: Int
    public let approvedCount: Int
    public let clips: [ClipAsset]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case totalSourceFiles = "total_source_files"
        case approvedCount = "approved_count"
        case clips
    }
}
