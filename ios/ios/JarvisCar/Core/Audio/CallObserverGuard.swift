import CallKit
import Foundation

public final class CallObserverGuard: NSObject, CXCallObserverDelegate, @unchecked Sendable {
    private let observer = CXCallObserver()
    private var activeCallStart: Date?
    public private(set) var isOnCall: Bool = false
    public var onCallEnded: ((TimeInterval) -> Void)?

    public override init() {
        super.init()
        observer.setDelegate(self, queue: nil)
        refreshState(now: Date())
    }

    public func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        refreshState(now: Date())
    }

    private func refreshState(now: Date) {
        let active = observer.calls.contains { !$0.hasEnded }
        if active && !isOnCall {
            isOnCall = true
            activeCallStart = now
        } else if !active && isOnCall {
            isOnCall = false
            let duration = activeCallStart.map { now.timeIntervalSince($0) } ?? 0
            activeCallStart = nil
            onCallEnded?(duration)
        }
    }
}
