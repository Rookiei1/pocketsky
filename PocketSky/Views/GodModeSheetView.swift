import SwiftUI

struct GodModeSheetView: View {
    @ObservedObject var viewModel: PocketSkyViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Miniature Worlds") {
                    ForEach(DioramaWorldID.allCases) { world in
                        Button {
                            viewModel.selectWorld(world)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(world.displayName)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text(world.country)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if let snap = viewModel.snapshots[world] {
                                    Text("\(snap.temperatureC)°")
                                        .font(.title3.bold())
                                        .foregroundStyle(.primary)
                                }
                                if viewModel.activeWorldID == world {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                    }
                }

                Section("Live Weather & Location") {
                    Button {
                        Task { await viewModel.syncAllLiveWeather(force: true) }
                    } label: {
                        Label(
                            viewModel.isSyncingLive ? "Syncing Apple Weather..." : "Sync All 4 Worlds Live",
                            systemImage: "arrow.triangle.2.circlepath"
                        )
                    }
                    .disabled(viewModel.isSyncingLive)

                    Button {
                        Task {
                            await viewModel.bindMyLocalCityToCurrentWorld()
                            dismiss()
                        }
                    } label: {
                        Label(
                            "Use My Current City in \(viewModel.activeWorldID.displayName)",
                            systemImage: "location.fill"
                        )
                    }
                    .disabled(viewModel.isSyncingLive)
                }

                Section("God Mode · Weather Sandbox") {
                    Picker("Weather", selection: Binding(
                        get: { viewModel.displayWeather },
                        set: { viewModel.setWeatherOverride($0) }
                    )) {
                        ForEach(WeatherKind.allCases) { kind in
                            Text(kind.label).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Time of Day")
                            Spacer()
                            Text(WorldCatalog.formatHour12(viewModel.displayHour))
                                .font(.subheadline.monospacedDigit().bold())
                                .foregroundStyle(.secondary)
                        }
                        Slider(
                            value: Binding(
                                get: { viewModel.displayHour },
                                set: { viewModel.scrubHour($0) }
                            ),
                            in: 0...23.95
                        )
                    }
                }

                Section("Home Screen Widgets") {
                    Button {
                        viewModel.saveCurrentStateToWidgetStore()
                        dismiss()
                    } label: {
                        Label("Update Home Screen Widget Snapshot Now", systemImage: "square.grid.2x2.fill")
                    }
                }

                Section {
                    if let url = URL(string: viewModel.currentSnapshot.attributionURLString) {
                        Link(destination: url) {
                            HStack {
                                Text(" Weather Data Sources")
                                Spacer()
                                Text(viewModel.currentSnapshot.source.badgeLabel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Worlds & Sandbox")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
