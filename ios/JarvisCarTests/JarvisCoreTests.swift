import AVFoundation
import XCTest
@testable import JarvisCar

private struct MockRouteProvider: RouteProviding {
    let outputs: [AudioOutputDescriptor]
    func currentOutputs() -> [AudioOutputDescriptor] { outputs }
}

private struct FixedClock: ClockProviding {
    var now: Date
    var monotonicSeconds: TimeInterval
}

private struct FixedRNG: RandomProviding {
    let unit: Double
    let intVal: Int
    func nextUnit() -> Double { unit }
    func nextInt(in range: ClosedRange<Int>) -> Int {
        min(max(intVal, range.lowerBound), range.upperBound)
    }
}

final class JarvisCoreTests: XCTestCase {
    func testUntrustedHeadphonesAndSpeakerRejected() {
        let speakerMonitor = VehicleRouteMonitor(routeProvider: MockRouteProvider(outputs: [
            AudioOutputDescriptor(portType: .builtInSpeaker, portName: "Speaker")
        ]))
        XCTAssertFalse(speakerMonitor.evaluate(enrolledNames: ["Ford Fusion"]).isTrustedVehicleRoute)

        let headphonesMonitor = VehicleRouteMonitor(routeProvider: MockRouteProvider(outputs: [
            AudioOutputDescriptor(portType: .bluetoothA2DP, portName: "AirPods Pro")
        ]))
        XCTAssertFalse(headphonesMonitor.evaluate(enrolledNames: ["Ford Fusion"]).isTrustedVehicleRoute)

        let fusionMonitor = VehicleRouteMonitor(routeProvider: MockRouteProvider(outputs: [
            AudioOutputDescriptor(portType: .bluetoothA2DP, portName: "Ford Fusion SYNC")
        ]))
        XCTAssertTrue(fusionMonitor.evaluate(enrolledNames: ["Ford Fusion"]).isTrustedVehicleRoute)

        let carPlayMonitor = VehicleRouteMonitor(routeProvider: MockRouteProvider(outputs: [
            AudioOutputDescriptor(portType: .carAudio, portName: "CarPlay")
        ]))
        XCTAssertTrue(carPlayMonitor.evaluate(enrolledNames: ["Ford Fusion"]).isTrustedVehicleRoute)
    }

    func testAutoModeConservativeMediaPolicy() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = SessionStore(directory: dir)
        let catalog = AssetCatalog(bundle: .main, manifestURL: nil)
        let engine = ContextEngine(catalog: catalog, store: store, rng: FixedRNG(unit: 0.9, intVal: 0))

        XCTAssertEqual(engine.effectiveMode(for: .none), .companion)
        XCTAssertEqual(engine.effectiveMode(for: .confirmedMusic), .music)
        XCTAssertEqual(engine.effectiveMode(for: .unknownExternalAudio), .silent)

        store.updateSettings {
            $0.modePolicy = .pinned
            $0.pinnedMode = .professional
        }
        XCTAssertEqual(engine.effectiveMode(for: .confirmedMusic), .professional)
    }

    func testSchedulerCapsAndMinimumGaps() {
        let scheduler = JourneyScheduler(rng: FixedRNG(unit: 0.5, intVal: 60))
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertFalse(scheduler.canSpeakDiscretionary(now: t0, mode: .silent))
        XCTAssertFalse(scheduler.canSpeakDiscretionary(now: t0, mode: .music))
        XCTAssertTrue(scheduler.canSpeakDiscretionary(now: t0, mode: .companion))

        scheduler.recordDiscretionarySpoken(at: t0)
        // Minimum gap for companion is 720s (12m)
        XCTAssertFalse(scheduler.canSpeakDiscretionary(now: t0.addingTimeInterval(300), mode: .companion))
        XCTAssertTrue(scheduler.canSpeakDiscretionary(now: t0.addingTimeInterval(800), mode: .companion))
    }

    func testBirthdayAndMemoryPersistence() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = SessionStore(directory: dir)
        store.updateMemory {
            $0.hasInitializedOnce = true
            $0.hasConnectedToFusionOnce = true
        }
        let reloaded = SessionStore(directory: dir)
        XCTAssertTrue(reloaded.memory.hasInitializedOnce)
        XCTAssertEqual(reloaded.settings.birthdayMonth, 5)
        XCTAssertEqual(reloaded.settings.birthdayDay, 23)
    }
}
