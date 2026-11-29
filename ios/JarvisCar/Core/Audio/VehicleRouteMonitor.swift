import AVFoundation
import Foundation

public struct AudioOutputDescriptor: Equatable, Sendable {
    public let portType: AVAudioSession.Port
    public let portName: String

    public init(portType: AVAudioSession.Port, portName: String) {
        self.portType = portType
        self.portName = portName
    }
}

public protocol RouteProviding: Sendable {
    func currentOutputs() -> [AudioOutputDescriptor]
}

public struct SystemRouteProvider: RouteProviding {
    public init() {}
    public func currentOutputs() -> [AudioOutputDescriptor] {
        AVAudioSession.sharedInstance().currentRoute.outputs.map {
            AudioOutputDescriptor(portType: $0.portType, portName: $0.portName)
        }
    }
}

public enum RouteEligibility: Equatable, Sendable {
    case eligibleCarPlay(portName: String)
    case eligibleEnrolledBluetooth(portName: String)
    case ineligible(reason: String)

    public var isTrustedVehicleRoute: Bool {
        switch self {
        case .eligibleCarPlay, .eligibleEnrolledBluetooth: return true
        case .ineligible: return false
        }
    }

    public var displayLabel: String {
        switch self {
        case .eligibleCarPlay(let name): return "CarPlay Audio (\(name))"
        case .eligibleEnrolledBluetooth(let name): return "Vehicle BT (\(name))"
        case .ineligible(let reason): return reason
        }
    }
}

public final class VehicleRouteMonitor: @unchecked Sendable {
    private let routeProvider: RouteProviding

    public init(routeProvider: RouteProviding = SystemRouteProvider()) {
        self.routeProvider = routeProvider
    }

    public func evaluate(enrolledNames: [String]) -> RouteEligibility {
        let outputs = routeProvider.currentOutputs()
        guard !outputs.isEmpty else {
            return .ineligible(reason: "No audio outputs")
        }

        // 1. CarPlay audio route is always trusted
        if let carPort = outputs.first(where: { $0.portType == .carAudio }) {
            return .eligibleCarPlay(portName: carPort.portName)
        }

        // 2. Explicitly enrolled vehicle Bluetooth output only (never generic headphones)
        let normalizedEnrolled = enrolledNames
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }

        for out in outputs where out.portType == .bluetoothA2DP || out.portType == .bluetoothHFP {
            let lower = out.portName.lowercased()
            if normalizedEnrolled.contains(where: { lower.contains($0) }) {
                return .eligibleEnrolledBluetooth(portName: out.portName)
            }
        }

        // Reject builtInSpeaker, builtInReceiver, headphones, unenrolled BT
        let names = outputs.map { "\($0.portType.rawValue): \($0.portName)" }.joined(separator: ", ")
        return .ineligible(reason: "Untrusted route (\(names))")
    }
}
