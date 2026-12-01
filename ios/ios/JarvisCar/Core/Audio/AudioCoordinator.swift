import AVFoundation
import Foundation

public final class AudioCoordinator: NSObject, AVAudioPlayerDelegate, @unchecked Sendable {
    private let catalog: AssetCatalog
    private var player: AVAudioPlayer?
    private var chimePlayer: AVAudioPlayer?
    private var completion: ((Bool) -> Void)?
    public private(set) var isPlayingOwnAudio: Bool = false

    public init(catalog: AssetCatalog) {
        self.catalog = catalog
        super.init()
    }

    public func play(
        clip: ClipAsset,
        withStartupChime: Bool,
        pauseAfterChimeMs: Int = 300,
        completion: @escaping (Bool) -> Void
    ) {
        guard let url = catalog.audioURL(for: clip) else {
            completion(false)
            return
        }
        stopImmediately()
        self.completion = completion

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
            try session.setActive(true)
            isPlayingOwnAudio = true

            if withStartupChime, let chimeURL = catalog.startupChimeURL() {
                let cp = try AVAudioPlayer(contentsOf: chimeURL)
                self.chimePlayer = cp
                cp.prepareToPlay()
                cp.play()
                let delay = cp.duration + Double(pauseAfterChimeMs) / 1000.0
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard let self, self.isPlayingOwnAudio else { return }
                    self.startClipPlayer(url: url)
                }
            } else {
                startClipPlayer(url: url)
            }
        } catch {
            deactivateSession()
            completion(false)
        }
    }

    public func playParkedPreview(clip: ClipAsset, completion: @escaping (Bool) -> Void) {
        guard let url = catalog.audioURL(for: clip) else {
            completion(false)
            return
        }
        stopImmediately()
        self.completion = completion
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
            isPlayingOwnAudio = true
            startClipPlayer(url: url)
        } catch {
            deactivateSession()
            completion(false)
        }
    }

    public func stopImmediately() {
        chimePlayer?.stop()
        chimePlayer = nil
        player?.stop()
        player = nil
        if isPlayingOwnAudio {
            deactivateSession()
            let cb = completion
            completion = nil
            cb?(false)
        }
    }

    private func startClipPlayer(url: URL) {
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.delegate = self
            p.prepareToPlay()
            self.player = p
            if !p.play() {
                finish(successfully: false)
            }
        } catch {
            finish(successfully: false)
        }
    }

    public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        finish(successfully: flag)
    }

    public func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        finish(successfully: false)
    }

    private func finish(successfully flag: Bool) {
        self.player = nil
        self.chimePlayer = nil
        deactivateSession()
        let cb = completion
        completion = nil
        cb?(flag)
    }

    private func deactivateSession() {
        isPlayingOwnAudio = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
