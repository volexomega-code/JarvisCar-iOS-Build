import SwiftUI

@MainActor
public final class JarvisAppRuntime {
    public static let shared = JarvisAppRuntime()
    public let coordinator: ConnectionCoordinator

    private init() {
        self.coordinator = ConnectionCoordinator()
    }
}

@main
public struct JarvisCarApp: App {
    @StateObject private var coordinator = JarvisAppRuntime.shared.coordinator

    public init() {}

    public var body: some Scene {
        WindowGroup {
            TabView {
                HomeView(coordinator: coordinator)
                    .tabItem { Label("Cockpit", systemImage: "car.fill") }
                SettingsView(coordinator: coordinator)
                    .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
                DiagnosticsView(coordinator: coordinator)
                    .tabItem { Label("Library", systemImage: "waveform.path") }
            }
            .preferredColorScheme(.dark)
            .tint(JarvisTheme.mint)
            .environment(\.layoutDirection, .leftToRight)
            .environment(\.locale, Locale(identifier: "en_US"))
        }
    }
}
