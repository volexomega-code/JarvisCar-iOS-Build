import SwiftUI

public struct HomeView: View {
    @ObservedObject var coordinator: ConnectionCoordinator
    @State private var masterEnabled: Bool = true
    @State private var modePolicy: ModePolicy = .auto
    @State private var pinnedMode: OperatingMode = .companion

    public init(coordinator: ConnectionCoordinator) {
        self.coordinator = coordinator
        _masterEnabled = State(initialValue: coordinator.store.settings.masterEnabled)
        _modePolicy = State(initialValue: coordinator.store.settings.modePolicy)
        _pinnedMode = State(initialValue: coordinator.store.settings.pinnedMode)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                connectionCard
                modeCard
                lastOutputCard
            }
            .padding(16)
        }
        .background(JarvisTheme.background.ignoresSafeArea())
        .environment(\.layoutDirection, .leftToRight)
        .onAppear { syncFromStore() }
    }

    private var headerCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("J.A.R.V.I.S.")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(JarvisTheme.textPrimary)
                Text("Ford Fusion · Automotive Voice Companion")
                    .font(.system(size: 13))
                    .foregroundColor(JarvisTheme.textSecondary)
            }
            Spacer()
            Button {
                masterEnabled.toggle()
                coordinator.store.updateSettings { $0.masterEnabled = masterEnabled }
                coordinator.evaluateRouteNow(reason: "homeToggle")
            } label: {
                Text(masterEnabled ? "Active" : "Paused")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(masterEnabled ? JarvisTheme.background : JarvisTheme.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(masterEnabled ? JarvisTheme.mint : JarvisTheme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(JarvisTheme.border, lineWidth: 1))
                    .cornerRadius(10)
            }
        }
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text(coordinator.phase.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(JarvisTheme.mint)
                Spacer()
                Text(formattedElapsed(coordinator.sessionElapsedS))
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundColor(JarvisTheme.textSecondary)
            }
            Text(coordinator.routeLabel)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(JarvisTheme.textPrimary)
            HStack(spacing: 12) {
                Label("Media: \(coordinator.mediaClass.rawValue)", systemImage: "waveform")
                Spacer()
                Text("Scenario: \(coordinator.activeScenario.displayName)")
            }
            .font(.system(size: 12))
            .foregroundColor(JarvisTheme.textSecondary)
        }
        .padding(16)
        .background(JarvisTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(JarvisTheme.border, lineWidth: 1))
        .cornerRadius(12)
    }

    private var modeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Operating Mode")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(JarvisTheme.textPrimary)
                Spacer()
                Text(modePolicy == .auto ? "Auto · \(coordinator.effectiveMode.rawValue)" : "Pinned · \(pinnedMode.rawValue)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(JarvisTheme.mint)
            }

            Toggle(isOn: Binding(
                get: { modePolicy == .auto },
                set: { isAuto in
                    modePolicy = isAuto ? .auto : .pinned
                    coordinator.store.updateSettings { $0.modePolicy = modePolicy }
                    coordinator.refreshMode()
                }
            )) {
                Text("Auto-adapt to Media")
                    .font(.system(size: 14))
                    .foregroundColor(JarvisTheme.textPrimary)
            }
            .tint(JarvisTheme.mint)

            ForEach(OperatingMode.allCases) { mode in
                let isSelected = (modePolicy == .pinned ? pinnedMode : coordinator.effectiveMode) == mode
                Button {
                    modePolicy = .pinned
                    pinnedMode = mode
                    coordinator.store.updateSettings {
                        $0.modePolicy = .pinned
                        $0.pinnedMode = mode
                    }
                    coordinator.refreshMode()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mode.rawValue)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(JarvisTheme.textPrimary)
                            Text(mode.subtitle)
                                .font(.system(size: 12))
                                .foregroundColor(JarvisTheme.textSecondary)
                        }
                        Spacer()
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(JarvisTheme.mint)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 48)
                    .background(isSelected ? JarvisTheme.surfaceActive : JarvisTheme.background)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? JarvisTheme.mint : JarvisTheme.border, lineWidth: 1))
                    .cornerRadius(10)
                }
            }
        }
        .padding(16)
        .background(JarvisTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(JarvisTheme.border, lineWidth: 1))
        .cornerRadius(12)
    }

    private var lastOutputCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Last Spoken Line")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(JarvisTheme.textPrimary)
                Spacer()
                Text(coordinator.lastSpokenClipId)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(JarvisTheme.mint)
            }
            Text(coordinator.lastSpokenText)
                .font(.system(size: 14))
                .foregroundColor(JarvisTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(JarvisTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(JarvisTheme.border, lineWidth: 1))
        .cornerRadius(12)
    }

    private var statusColor: Color {
        switch coordinator.phase {
        case .greeted, .active: return JarvisTheme.mint
        case .candidate, .routeWait, .reconnectGrace, .interrupted: return JarvisTheme.warning
        default: return JarvisTheme.textSecondary
        }
    }

    private func formattedElapsed(_ s: TimeInterval) -> String {
        let total = Int(s)
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }

    private func syncFromStore() {
        masterEnabled = coordinator.store.settings.masterEnabled
        modePolicy = coordinator.store.settings.modePolicy
        pinnedMode = coordinator.store.settings.pinnedMode
    }
}
