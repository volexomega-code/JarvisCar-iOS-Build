import Foundation

public final class AssetCatalog: @unchecked Sendable {
    public private(set) var approvedClips: [ClipAsset] = []
    public private(set) var allClips: [ClipAsset] = []
    public private(set) var loadError: String?

    private var byId: [String: ClipAsset] = [:]
    private let bundle: Bundle

    public init(bundle: Bundle = .main, manifestURL: URL? = nil) {
        self.bundle = bundle
        load(manifestURL: manifestURL)
    }

    public func load(manifestURL: URL? = nil) {
        let url = manifestURL ?? bundle.url(forResource: "manifest", withExtension: "json")
        guard let url else {
            loadError = "manifest.json not found in app bundle."
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(AssetManifest.self, from: data)
            self.allClips = decoded.clips
            self.approvedClips = decoded.clips.filter { $0.reviewStatus == .approved }
            self.byId = Dictionary(uniqueKeysWithValues: approvedClips.map { ($0.id, $0) })
            self.loadError = nil
        } catch {
            loadError = "Failed to decode manifest.json: \(error.localizedDescription)"
        }
    }

    public func clip(id: String) -> ClipAsset? {
        byId[id]
    }

    public func clips(forEvent event: String, scenario: String? = nil) -> [ClipAsset] {
        approvedClips.filter { clip in
            clip.event == event && (scenario == nil || clip.scenario == scenario)
        }
    }

    public func audioURL(for clip: ClipAsset) -> URL? {
        guard clip.reviewStatus == .approved else { return nil }
        let fileName = (clip.assetPath as NSString).lastPathComponent
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        return bundle.url(forResource: base, withExtension: ext, subdirectory: "Audio")
            ?? bundle.url(forResource: base, withExtension: ext)
    }

    public func startupChimeURL() -> URL? {
        bundle.url(forResource: "chime_connect", withExtension: "wav", subdirectory: "Audio")
            ?? bundle.url(forResource: "chime_connect", withExtension: "wav")
    }
}
