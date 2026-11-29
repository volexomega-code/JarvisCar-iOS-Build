import SwiftUI

public struct SettingsView: View {
    @ObservedObject var coordinator: ConnectionCoordinator
    @State private var greetings: Bool = true
    @State private var commentary: Bool = true
    @State private var mediaOutro: Bool = true
    @State private var birthday: Bool = true
    @State private var chime: Bool = true
    @State private var allowCinematicAuto: Bool = false
    @State private var quietPref: OperatingMode = .companion

    public init(coordinator: ConnectionCoordinator) {
        self.coordinator = coordinator
        let s = coordinator.store.settings
        _greetings = State(initialValue: s.greetingsEnabled)
        _commentary = State(initialValue: s.commentaryEnabled)
        _mediaOutro = State(initialValue: s.mediaOutroEnabled)
        _birthday = State(initialValue: s.birthdayEnabled)
        _chime = State(initialValue: s.startupChimeEnabled)
        _allowCinematicAuto = State(initialValue: s.allowCinematicInAuto)
        _quietPref = State(initialValue: s.quietRoutePreference)
    }

    public var body: some View {
        Form {
            Section("Voice Behavior") {
                Toggle("Connection Greetings", isOn: $greetings)
                Toggle("Drive Commentary", isOn: $commentary)
                Toggle("Music Outros (25%)", isOn: $mediaOutro)
                Toggle("Startup 2-Tone Chime", isOn: $chime)
                Toggle("Birthday Greeting (May 23)", isOn: $birthday)
            }
            Section("Auto Policy Preference") {
                Picker("Quiet Cabin Mode", selection: $quietPref) {
                    ForEach([OperatingMode.silent, .professional, .companion, .cinematic], id: \.self) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                Toggle("Allow Cinematic in Auto", isOn: $allowCinematicAuto)
            }
            Section("Vehicle & History") {
                Button("Forget Trusted Vehicle") {
                    coordinator.store.forgetTrustedVehicles()
                    coordinator.evaluateRouteNow(reason: "forgetVehicle")
                }
                .foregroundColor(JarvisTheme.warning)

                Button("Clear Session History", role: .destructive) {
                    coordinator.store.clearHistory()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(JarvisTheme.background)
        .tint(JarvisTheme.mint)
        .environment(\.layoutDirection, .leftToRight)
        .onChange(of: greetings) { _, v in coordinator.store.updateSettings { $0.greetingsEnabled = v } }
        .onChange(of: commentary) { _, v in coordinator.store.updateSettings { $0.commentaryEnabled = v } }
        .onChange(of: mediaOutro) { _, v in coordinator.store.updateSettings { $0.mediaOutroEnabled = v } }
        .onChange(of: birthday) { _, v in coordinator.store.updateSettings { $0.birthdayEnabled = v } }
        .onChange(of: chime) { _, v in coordinator.store.updateSettings { $0.startupChimeEnabled = v } }
        .onChange(of: allowCinematicAuto) { _, v in coordinator.store.updateSettings { $0.allowCinematicInAuto = v } }
        .onChange(of: quietPref) { _, v in
            coordinator.store.updateSettings { $0.quietRoutePreference = v }
            coordinator.refreshMode()
        }
    }
}
