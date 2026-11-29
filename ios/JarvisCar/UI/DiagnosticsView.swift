import SwiftUI

public struct DiagnosticsView: View {
    @ObservedObject var coordinator: ConnectionCoordinator
    @State private var searchText: String = ""

    public init(coordinator: ConnectionCoordinator) {
        self.coordinator = coordinator
    }

    private var filteredClips: [ClipAsset] {
        let base = coordinator.catalog.approvedClips
        guard !searchText.isEmpty else { return base }
        return base.filter {
            $0.id.localizedCaseInsensitiveContains(searchText) ||
            $0.transcript.localizedCaseInsensitiveContains(searchText) ||
            $0.event.localizedCaseInsensitiveContains(searchText)
        }
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("Asset Status") {
                    LabeledContent("Approved Clips", value: "\(coordinator.catalog.approvedClips.count)")
                    LabeledContent("Total Catalog Entries", value: "\(coordinator.catalog.allClips.count)")
                    LabeledContent("Total Sessions", value: "\(coordinator.store.memory.totalSessions)")
                    if let err = coordinator.catalog.loadError {
                        Text(err).foregroundColor(.red)
                    }
                }

                Section("Approved Voice Vault (Parked Preview)") {
                    ForEach(filteredClips) { clip in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(clip.id)
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .foregroundColor(JarvisTheme.mint)
                                Spacer()
                                Text("\(clip.durationMs) ms")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(JarvisTheme.textSecondary)
                            }
                            Text(clip.transcript)
                                .font(.system(size: 13))
                                .foregroundColor(JarvisTheme.textPrimary)
                            Button("Preview on Current Audio") {
                                coordinator.playParkedPreview(clip: clip)
                            }
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(JarvisTheme.mint)
                            .frame(minHeight: 44)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Filter clips")
            .scrollContentBackground(.hidden)
            .background(JarvisTheme.background)
            .navigationTitle("Diagnostics & Library")
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
