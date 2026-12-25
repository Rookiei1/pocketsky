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
                // 0. Crystal-clear Concept Summary Banner
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "location.fill")
                                .foregroundStyle(.blue)
                            Text(viewModel.localWeatherSnapshot != nil
                                 ? L10n.format("Weather: %@", viewModel.headerDisplayCityName)
                                 : (viewModel.weatherMode == .localWeather
                                    ? L10n.string("Weather: Preview (set city below)")
                                    : L10n.format("Weather: %@", viewModel.activeWorldID.displayName)))
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "arrow.right")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Text(L10n.format("3D: %@", viewModel.activeWorldID.displayName))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.blue)
                        }
                        Text(L10n.string("PocketSky separates weather from scenery: your real-time local weather drives the sky, rain, snow, and temperature inside whichever 3D world you pick."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }

                // 1. Weather Mode: My Local Weather on ANY 3D World vs World's Own Weather
                Section {
                    Picker(L10n.string("Weather Source"), selection: Binding(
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
                                ? L10n.format("Refresh My GPS Weather (%@)", viewModel.homeCity!.localizedName)
                                : L10n.string("Use My Local Weather (GPS)"),
                            systemImage: "location.fill"
                        )
                    }
                    .disabled(viewModel.isSyncingLive)

                    HStack {
                        TextField(L10n.string("Search any city (e.g. Dubai, London, Riyadh)"), text: $searchQuery)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.search)
                            .onSubmit { performSearch() }
                        Button(L10n.string("Set")) { performSearch() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(searchQuery.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSyncingLive)
                    }
                } header: {
                    Text(L10n.string("1. Weather Source (Your Local Weather)"))
                } footer: {
                    Text(L10n.string("In My Weather mode, your own city's real-time Apple Weather drives whichever 3D world you pick."))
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
                    Text(L10n.string("2. 3D Background World (Pick Any Region)"))
                } footer: {
                    Text(L10n.string("Your chosen weather plays inside any of these 7 3D scenes. Star favorites to cycle them in your widget."))
                }

                // 3. Major Global Cities Quick-Pick (Riyadh, Dubai, London, New York, Tokyo, ...)
                ForEach(groupedRegions, id: \.0) { region, cities in
                    Section(L10n.format("Major Cities · %@", L10n.string(region))) {
                        ForEach(cities) { city in
                            Button {
                                Task {
                                    await viewModel.setHomeCityPreset(city, switchToRecommendedWorld: false)
                                    dismiss()
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(city.localizedName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(city.localizedCountry)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if viewModel.homeCity?.id == city.id {
                                        Text(L10n.string("My City"))
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Color.blue.opacity(0.18), in: Capsule())
                                            .foregroundStyle(.blue)
                                    } else {
                                        Text(L10n.string("Use Weather"))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                // 4. God Mode Sandbox Controls
                Section(L10n.string("God Mode · Play With Sky & Weather")) {
                    Picker(L10n.string("Weather"), selection: Binding(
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
                            Text(L10n.string("Time of Day"))
                            Spacer()
                            Text(WorldCatalog.formatHourLocalized(viewModel.displayHour))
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
                        Label(L10n.string("Sync Current 3D World to Widget Now"), systemImage: "square.grid.2x2.fill")
                    }
                    Button {
                        Task { await viewModel.syncAllWorldsLive(force: true) }
                    } label: {
                        Label(L10n.string("Refresh All Global Forecasts"), systemImage: "arrow.triangle.2.circlepath")
                    }
                } header: {
                    Text(L10n.string("Home Screen Widgets"))
                } footer: {
                    Text(L10n.string("To add on iPhone: long-press the Home Screen, tap Edit (or +), then search \"PocketSky\" for Small & Medium widgets. Lock Screen widgets are also supported."))
                }

                Section {
                    if let url = URL(string: viewModel.activeWeatherSnapshot.attributionURLString) {
                        Link(destination: url) {
                            HStack {
                                Text(L10n.string(" Weather Data Sources"))
                                Spacer()
                                Text(viewModel.activeWeatherSnapshot.source.badgeLabel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(L10n.string("Worlds & Cities"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.string("Done")) { dismiss() }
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
