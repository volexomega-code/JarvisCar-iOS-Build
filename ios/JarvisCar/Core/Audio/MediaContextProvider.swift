import AVFoundation
import Foundation
import MediaPlayer

public protocol MediaStateProviding: Sendable {
    func sampleMediaClass() -> MediaPlaybackClass
}

public struct SystemMediaStateProvider: MediaStateProviding {
    public init() {}

    public func sampleMediaClass() -> MediaPlaybackClass {
        let session = AVAudioSession.sharedInstance()
        if !session.isOtherAudioPlaying && !session.secondaryAudioShouldBeSilencedHint {
            return .none
        }
        // Conservative classification: only claim confirmedMusic if systemMusicPlayer is actively playing
        let musicState = MPMusicPlayerController.systemMusicPlayer.playbackState
        if musicState == .playing {
            return .confirmedMusic
        }
        return .unknownExternalAudio
    }
}

public final class MediaContextProvider: @unchecked Sendable {
    private let provider: MediaStateProviding
    private let stabilitySeconds: TimeInterval
    private var pendingClass: MediaPlaybackClass?
    private var pendingSince: Date?
    public private(set) var stableClass: MediaPlaybackClass = .none

    public init(provider: MediaStateProviding = SystemMediaStateProvider(), stabilitySeconds: TimeInterval = 15.0) {
        self.provider = provider
        self.stabilitySeconds = stabilitySeconds
    }

    @discardableResult
    public func evaluate(now: Date) -> MediaPlaybackClass {
        let sampled = provider.sampleMediaClass()
        if sampled == stableClass {
            pendingClass = nil
            pendingSince = nil
            return stableClass
        }
        if pendingClass != sampled {
            pendingClass = sampled
            pendingSince = now
            return stableClass
        }
        if let since = pendingSince, now.timeIntervalSince(since) >= stabilitySeconds {
            stableClass = sampled
            pendingClass = nil
            pendingSince = nil
        }
        return stableClass
    }

    public func currentInstantSample() -> MediaPlaybackClass {
        provider.sampleMediaClass()
    }
}
