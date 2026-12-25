import SwiftUI

struct GodModeSheetView: View {
    @ObservedObject var viewModel: PocketSkyViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var searchQuery = ""

    private var groupedRegions: [(String, [CityPreset])] {
        let order = ["Middle East", "Europe", "Americas", "Asia-Pacific"]
        return order.compactMap { region in
            let list = GlobalCityDirectory.majorCities.filter { $0.regionTag == region }
            return list.isEmpty ? nil : (region, list)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                // 1. Weather Mode: My Local Weather on ANY 3D World vs World's Own Weather
                Section {
                    Picker("Weather Source", selection: Binding(
                        get: { viewModel.weatherMode },
                        set: { viewModel.setWeatherMode($0) }
                    )) {
                        ForEach(WeatherFeedMode.allCases) { mode in
                            Text(mode.shortTitle).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Button {
                        Task {
                            await viewModel.refreshLocalWeather(requestGPSIfUnset: true)
                            dismiss()
                        }
                    } label: {
                        Label(
                            viewModel.homeCity != nil
                                ? "Refresh My GPS Weather (\(viewModel.homeCity!.name))"
                                : "Use My Local Weather (GPS)",
                            systemImage: "location.fill"
                        )
                    }
                    .disabled(viewModel.isSyncingLive)

                    HStack {
                        TextField("Search any city (e.g. Dubai, London, Riyadh)", text: $searchQuery)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.search)
                            .onSubmit { performSearch() }
                        Button("Set") { performSearch() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(searchQuery.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSyncingLive)
                    }
                } header: {
                    Text("Local Weather Driver")
                } footer: {
                    Text("In My Weather mode, your own city's real-time Apple Weather drives whichever 3D world you pick.")
                }

                // 2. Choose Your Favorite 3D Miniature Worlds
                Section {
                    ForEach(DioramaWorldID.allCases) { world in
                        let inCollection = viewModel.selectedWorlds.contains(world)
                        HStack(spacing: 12) {
                            Button {
                                viewModel.toggleWorldInCollection(world)
                            } label: {
                                Image(systemName: inCollection ? "star.fill" : "star")
                                    .foregroundStyle(inCollection ? .yellow : .secondary)
                            }
                            .buttonStyle(.plain)

                            Button {
                                if !inCollection {
                                    viewModel.toggleWorldInCollection(world)
                                }
                                viewModel.selectWorld(world)
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(world.displayName)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        Text("\(world.themeSubtitle) · \(world.country)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if let snap = viewModel.snapshots[world] {
                                        Text("\(snap.temperatureC)°")
                                            .font(.subheadline.bold())
                                            .foregroundStyle(.secondary)
                                    }
                                    if viewModel.activeWorldID == world {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.blue)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } header: {
                    Text("7 Miniature 3D Worlds (Star to include in Widget)")
                }

                // 3. Major Global Cities Quick-Pick (Riyadh, Dubai, London, New York, Tokyo, ...)
                ForEach(groupedRegions, id: \.0) { region, cities in
                    Section("Major Cities · \(region)") {
                        ForEach(cities) { city in
                            Button {
                                Task {
                                    await viewModel.setHomeCityPreset(city, switchToRecommendedWorld: false)
                                    dismiss()
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(city.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(city.country)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if viewModel.homeCity?.id == city.id {
                                        Text("My City")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Color.blue.opacity(0.18), in: Capsule())
                                            .foregroundStyle(.blue)
                                    } else {
                                        Text("Use Weather")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                // 4. God Mode Sandbox Controls
                Section("God Mode · Play With Sky & Weather") {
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

                // 5. Widget & Apple Weather Attribution
                Section {
                    Button {
                        viewModel.saveCurrentStateToWidgetStore(showFeedback: true)
                        dismiss()
                    } label: {
                        Label("Sync Current 3D World to Widget Now", systemImage: "square.grid.2x2.fill")
                    }
                    Button {
                        Task { await viewModel.syncAllWorldsLive(force: true) }
                    } label: {
                        Label("Refresh All Global Forecasts", systemImage: "arrow.triangle.2.circlepath")
                    }
                } header: {
                    Text("Home Screen Widgets")
                } footer: {
                    Text("To add on iPhone: long-press the Home Screen, tap Edit (or +), then search \"PocketSky\" for Small & Medium widgets. Lock Screen widgets are also supported.")
                }

                Section {
                    if let url = URL(string: viewModel.activeWeatherSnapshot.attributionURLString) {
                        Link(destination: url) {
                            HStack {
                                Text(" Weather Data Sources")
                                Spacer()
                                Text(viewModel.activeWeatherSnapshot.source.badgeLabel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Worlds & Cities")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func performSearch() {
        let q = searchQuery
        Task {
            if await viewModel.searchAndSetHomeCity(query: q) {
                searchQuery = ""
                dismiss()
            }
        }
    }
}
