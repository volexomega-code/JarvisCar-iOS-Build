import Foundation

public final class SessionStore: @unchecked Sendable {
    private let fileManager = FileManager.default
    private let settingsURL: URL
    private let memoryURL: URL
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    public private(set) var settings: DriverSettings
    public private(set) var memory: PersistedMemory

    public init(directory: URL? = nil) {
        let baseDir = directory ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("JarvisCar", isDirectory: true)
        try? fileManager.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.settingsURL = baseDir.appendingPathComponent("settings.json")
        self.memoryURL = baseDir.appendingPathComponent("memory.json")
        self.settings = Self.read(DriverSettings.self, from: settingsURL, decoder: decoder) ?? DriverSettings()
        self.memory = Self.read(PersistedMemory.self, from: memoryURL, decoder: decoder) ?? PersistedMemory()
    }

    public func updateSettings(_ transform: (inout DriverSettings) -> Void) {
        transform(&settings)
        writeAtomic(settings, to: settingsURL)
    }

    public func updateMemory(_ transform: (inout PersistedMemory) -> Void) {
        transform(&memory)
        writeAtomic(memory, to: memoryURL)
    }

    public func forgetTrustedVehicles() {
        updateSettings { $0.enrolledVehicleNames = [] }
        updateMemory { $0.hasConnectedToFusionOnce = false }
    }

    public func clearHistory() {
        memory = PersistedMemory()
        writeAtomic(memory, to: memoryURL)
    }

    private static func read<T: Decodable>(_ type: T.Type, from url: URL, decoder: JSONDecoder) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func writeAtomic<T: Encodable>(_ value: T, to url: URL) {
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
