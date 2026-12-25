import Combine
import CoreLocation
import Foundation
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class PocketSkyViewModel: ObservableObject {
    @Published var activeWorldID: DioramaWorldID = .tokyo
    @Published var selectedWorlds: [DioramaWorldID] = DioramaWorldID.allCases
    @Published var snapshots: [DioramaWorldID: WorldWeatherSnapshot] = [:]
    @Published var localWeatherSnapshot: WorldWeatherSnapshot?
    @Published var homeCity: CityPreset?

    @Published var weatherMode: WeatherFeedMode = .localWeather
    @Published var displayHour: Double = 2.5
    @Published var displayWeather: WeatherKind = .rain
    @Published var zermattSelectedDayIndex: Int = 4
    @Published var peggySelectedSlotIndex: Int = 2

    @Published var isPlayingDay: Bool = false
    @Published var isAudioEnabled: Bool = false
    @Published var isSyncingLive: Bool = false
    @Published var toastMessage: String?

    let sceneController = DioramaSceneController()
    private let audioEngine = AmbientAudioEngine()
    private let locationService = LocationService()
    private let repository = WeatherRepository.shared
    private let store = SharedSnapshotStore.shared

    private var playTimer: Timer?
    private var toastTask: Task<Void, Never>?
    private var snapshotDebounceTask: Task<Void, Never>?

    init() {
        for world in DioramaWorldID.allCases {
            snapshots[world] = WorldCatalog.defaultSnapshot(for: world)
        }
        selectedWorlds = store.selectedWorlds
        homeCity = store.homeCity
        weatherMode = store.weatherFeedMode

        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-PocketSkyWorld"), idx + 1 < args.count,
           let parsed = DioramaWorldID(rawValue: args[idx + 1]) {
            activeWorldID = parsed
            weatherMode = .cityLive
        } else {
            activeWorldID = selectedWorlds.contains(store.selectedWorldID) ? store.selectedWorldID : (selectedWorlds.first ?? .tokyo)
        }
        applyCurrentModeToDisplay()
    }

    /// The active weather snapshot driving the currently displayed 3D diorama world.
    var activeWeatherSnapshot: WorldWeatherSnapshot {
        if weatherMode == .localWeather, let local = localWeatherSnapshot {
            return WorldWeatherSnapshot(
                worldID: activeWorldID,
                cityName: activeWorldID.englishName,
                country: activeWorldID.englishCountry,
                temperatureC: local.temperatureC,
                weather: local.weather,
                windKmh: local.windKmh,
                windDirectionDeg: local.windDirectionDeg,
                snowDepthCm: local.snowDepthCm,
                localHour: local.localHour,
                poeticCaption: WorldCatalog.poeticCaptionKey(for: activeWorldID, weather: local.weather),
                hourly: local.hourly,
                daily: local.daily,
                source: local.source,
                attributionURLString: local.attributionURLString,
                updatedAt: local.updatedAt,
                drivenByLocalCity: local.cityName
            )
        }
        return snapshots[activeWorldID] ?? WorldCatalog.defaultSnapshot(for: activeWorldID)
    }

    var atmosphere: AtmosphereState {
        AtmosphereState.compute(hour: displayHour, weather: displayWeather, world: activeWorldID)
    }

    var shownTemperatureC: Int {
        let snap = activeWeatherSnapshot
        if activeWorldID == .zermatt, snap.daily.indices.contains(zermattSelectedDayIndex), weatherMode != .sandbox {
            return snap.daily[zermattSelectedDayIndex].highC
        }
        return WorldCatalog.temperatureForHour(
            baseTemp: snap.temperatureC,
            hour: displayHour,
            hourly: snap.hourly
        )
    }

    var shownWindKmh: Int {
        let base = activeWeatherSnapshot.windKmh
        switch displayWeather {
        case .gale: return max(62, base)
        case .rain: return max(24, min(48, base))
        case .snow: return max(14, min(32, base))
        case .clear: return min(18, max(6, base))
        }
    }

    /// Big hero city title: shows the user's actual local weather city in My Weather mode,
    /// otherwise the selected 3D world's city name.
    var headerDisplayCityName: String {
        if weatherMode == .localWeather, let local = localWeatherSnapshot {
            return L10n.string(local.cityName)
        }
        return activeWorldID.displayName
    }

    /// Clearly distinguishes weather source from the chosen 3D background world.
    var heroSubtitle: String {
        let sceneCaption = WorldCatalog.poeticCaption(for: activeWorldID, weather: displayWeather)
        switch weatherMode {
        case .localWeather:
            if localWeatherSnapshot != nil {
                return L10n.format("3D world: %1$@ · %2$@", activeWorldID.displayName, sceneCaption)
            }
            return L10n.format("Preview in %1$@ · Tap to set your local weather", activeWorldID.displayName)
        case .cityLive:
            return L10n.format("%1$@ live weather · %2$@", activeWorldID.displayName, sceneCaption)
        case .sandbox:
            return L10n.format("Sandbox in %1$@ · %2$@", activeWorldID.displayName, sceneCaption)
        }
    }

    var poeticCaption: String {
        let snap = activeWeatherSnapshot
        if activeWorldID == .zermatt, snap.daily.indices.contains(zermattSelectedDayIndex), displayWeather == .clear {
            let hi = snap.daily[zermattSelectedDayIndex].highC
            return hi < 0
                ? L10n.format("Clear and cold, minus %lld", abs(hi))
                : L10n.format("Crisp alpine sun, %lld°", hi)
        }
        if weatherMode == .localWeather, let homeName = snap.drivenByLocalCity {
            return L10n.format("%1$@ weather · %2$@", L10n.string(homeName), WorldCatalog.poeticCaption(for: activeWorldID, weather: displayWeather))
        }
        return WorldCatalog.poeticCaption(for: activeWorldID, weather: displayWeather)
    }

    // MARK: - World Collection & Navigation

    func selectWorld(_ id: DioramaWorldID) {
        stopPlayDay()
        activeWorldID = id
        store.selectedWorldID = id
        if weatherMode == .sandbox {
            weatherMode = (localWeatherSnapshot != nil) ? .localWeather : .cityLive
        }
        applyCurrentModeToDisplay()
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        hapticLight()
        scheduleWidgetSnapshotSave()
    }

    func toggleWorldInCollection(_ id: DioramaWorldID) {
        if selectedWorlds.contains(id) {
            guard selectedWorlds.count > 1 else {
                showToast(L10n.string("Keep at least 1 world in your collection"))
                return
            }
            selectedWorlds.removeAll { $0 == id }
            if activeWorldID == id, let first = selectedWorlds.first {
                selectWorld(first)
            }
        } else {
            selectedWorlds.append(id)
        }
        store.selectedWorlds = selectedWorlds
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setWeatherMode(_ mode: WeatherFeedMode) {
        stopPlayDay()
        weatherMode = mode
        store.weatherFeedMode = mode
        if mode == .localWeather && localWeatherSnapshot == nil {
            Task { await refreshLocalWeather(requestGPSIfUnset: true) }
        } else {
            applyCurrentModeToDisplay()
            audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
            scheduleWidgetSnapshotSave()
        }
        hapticLight()
    }

    func toggleLocalVsCityMode() {
        if weatherMode == .localWeather {
            setWeatherMode(.cityLive)
            showToast(L10n.format("Showing %@'s own live weather", activeWorldID.displayName))
        } else {
            setWeatherMode(.localWeather)
            if let name = localWeatherSnapshot?.cityName ?? homeCity?.name {
                showToast(L10n.format("Driving %1$@ with %2$@'s weather", activeWorldID.displayName, L10n.string(name)))
            }
        }
    }

    private func applyCurrentModeToDisplay() {
        let snap = activeWeatherSnapshot
        displayHour = snap.localHour
        displayWeather = snap.weather
        if activeWorldID == .zermatt {
            zermattSelectedDayIndex = min(4, max(0, snap.daily.count - 1))
        } else if activeWorldID == .peggysCove {
            peggySelectedSlotIndex = 2
        }
    }

    func setWeatherOverride(_ kind: WeatherKind) {
        weatherMode = .sandbox
        displayWeather = kind
        audioEngine.updateWeather(kind, isEnabled: isAudioEnabled)
        hapticLight()
        scheduleWidgetSnapshotSave()
    }

    func scrubHour(_ newHour: Double) {
        stopPlayDay()
        displayHour = ((newHour.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
        weatherMode = .sandbox
        scheduleWidgetSnapshotSave(delayMs: 300)
    }

    func selectZermattDay(_ idx: Int) {
        let snap = activeWeatherSnapshot
        guard snap.daily.indices.contains(idx) else { return }
        stopPlayDay()
        zermattSelectedDayIndex = idx
        let day = snap.daily[idx]
        displayWeather = day.weather
        displayHour = day.sampleHour
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        hapticLight()
        scheduleWidgetSnapshotSave()
    }

    func selectPeggySlot(_ slotIndex: Int) {
        stopPlayDay()
        peggySelectedSlotIndex = slotIndex
        let presets: [(Double, WeatherKind, Int, Double)] = [
            (15.0, .rain, 48, 28),
            (18.0, .gale, 64, 36),
            (21.0, .gale, 77, 42)
        ]
        guard presets.indices.contains(slotIndex) else { return }
        let p = presets[slotIndex]
        displayHour = p.0
        displayWeather = p.1
        var snap = snapshots[activeWorldID] ?? WorldCatalog.defaultSnapshot(for: activeWorldID)
        snap.windKmh = p.2
        snap.windDirectionDeg = p.3
        snapshots[activeWorldID] = snap
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        hapticLight()
        scheduleWidgetSnapshotSave()
    }

    func togglePlayDay() {
        if isPlayingDay {
            stopPlayDay()
        } else {
            isPlayingDay = true
            hapticLight()
            playTimer?.invalidate()
            playTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.isPlayingDay else { return }
                    self.displayHour = (self.displayHour + 0.085).truncatingRemainder(dividingBy: 24.0)
                }
            }
        }
    }

    func stopPlayDay() {
        isPlayingDay = false
        playTimer?.invalidate()
        playTimer = nil
    }

    func toggleAudio() {
        isAudioEnabled.toggle()
        audioEngine.setEnabled(isAudioEnabled, weather: displayWeather)
        hapticLight()
        showToast(L10n.string(isAudioEnabled ? "Ambient weather audio on" : "Audio muted"))
    }

    func triggerEasterEgg() {
        let msg = sceneController.triggerEasterEgg()
        audioEngine.playEasterEggSound(for: activeWorldID, isEnabled: isAudioEnabled)
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
        showToast(msg)
        scheduleWidgetSnapshotSave(delayMs: 260)
    }

    // MARK: - Live Apple WeatherKit & Local City Sync

    func initialSync() async {
        scheduleWidgetSnapshotSave(delayMs: 350)
        if ProcessInfo.processInfo.arguments.contains("-PocketSkyShowcaseOnly") {
            return
        }
        await syncAllWorldsLive(force: false)
        if weatherMode == .localWeather {
            await refreshLocalWeather(requestGPSIfUnset: false)
        }
    }

    func syncAllWorldsLive(force: Bool = false) async {
        isSyncingLive = true
        defer { isSyncingLive = false }

        await withTaskGroup(of: (DioramaWorldID, WorldWeatherSnapshot).self) { group in
            for world in DioramaWorldID.allCases {
                group.addTask {
                    let snap = await self.repository.fetchWeather(for: world, forceRefresh: force)
                    return (world, snap)
                }
            }
            for await (world, snap) in group {
                snapshots[world] = snap
                if weatherMode == .cityLive {
                    store.saveSnapshot(snap)
                }
            }
        }

        if weatherMode == .cityLive {
            applyCurrentModeToDisplay()
        }
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        scheduleWidgetSnapshotSave(delayMs: 320)
        if force {
            showToast(L10n.format("Synced all 7 worlds (%@)", activeWeatherSnapshot.source.badgeLabel))
        }
    }

    /// Sets user's local weather driver from real GPS so ANY of the 7 3D worlds reflects their actual weather outside!
    func refreshLocalWeather(requestGPSIfUnset: Bool) async {
        isSyncingLive = true
        defer { isSyncingLive = false }

        var chosenCity = homeCity
        if chosenCity == nil || requestGPSIfUnset {
            if let place = await locationService.requestCurrentPlace() {
                let resolved = CityPreset(
                    id: "gps-current",
                    name: place.cityName,
                    country: place.country,
                    regionTag: "Current Location",
                    latitude: place.coordinate.latitude,
                    longitude: place.coordinate.longitude,
                    timeZoneIdentifier: place.timeZone.identifier,
                    recommendedWorld: activeWorldID
                )
                chosenCity = resolved
                homeCity = resolved
                store.homeCity = resolved
            }
        }

        guard let city = chosenCity else {
            if requestGPSIfUnset {
                showToast(L10n.string("Pick your home city below or allow Location"))
            }
            return
        }

        let snap = await repository.fetchWeather(
            for: activeWorldID,
            customCoordinate: CLLocationCoordinate2D(latitude: city.latitude, longitude: city.longitude),
            customCityName: city.name,
            customCountry: city.country,
            customTimeZone: TimeZone(identifier: city.timeZoneIdentifier) ?? .current,
            forceRefresh: true
        )
        localWeatherSnapshot = snap
        weatherMode = .localWeather
        store.weatherFeedMode = .localWeather
        applyCurrentModeToDisplay()
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        scheduleWidgetSnapshotSave(delayMs: 280)
        showToast(L10n.format("Your weather (%@) now drives every 3D world", city.localizedName))
    }

    /// Lets the user choose ANY major city (Riyadh, Dubai, London, New York, etc.) as their Home Local Weather OR jump straight into its matching 3D world.
    func setHomeCityPreset(_ preset: CityPreset, switchToRecommendedWorld: Bool = false) async {
        homeCity = preset
        store.homeCity = preset
        if switchToRecommendedWorld {
            activeWorldID = preset.recommendedWorld
            store.selectedWorldID = preset.recommendedWorld
            if !selectedWorlds.contains(preset.recommendedWorld) {
                selectedWorlds.append(preset.recommendedWorld)
                store.selectedWorlds = selectedWorlds
            }
        }
        await refreshLocalWeather(requestGPSIfUnset: false)
    }

    func searchAndSetHomeCity(query: String) async -> Bool {
        isSyncingLive = true
        let place = await locationService.searchCity(query: query)
        isSyncingLive = false
        guard let place else {
            showToast(L10n.format("Could not find \"%@\" — try another city name", query))
            return false
        }
        let preset = CityPreset(
            id: "custom-\(place.cityName.lowercased())",
            name: place.cityName,
            country: place.country,
            regionTag: "Custom",
            latitude: place.coordinate.latitude,
            longitude: place.coordinate.longitude,
            timeZoneIdentifier: place.timeZone.identifier,
            recommendedWorld: activeWorldID
        )
        await setHomeCityPreset(preset, switchToRecommendedWorld: false)
        return true
    }

    // MARK: - WidgetKit Snapshot Bridge

    func scheduleWidgetSnapshotSave(delayMs: UInt64 = 250) {
        snapshotDebounceTask?.cancel()
        snapshotDebounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delayMs * 1_000_000)
            guard !Task.isCancelled, let self else { return }
            self.saveCurrentStateToWidgetStore()
        }
    }

    func saveCurrentStateToWidgetStore(showFeedback: Bool = false) {
        var snap = activeWeatherSnapshot
        snap.localHour = displayHour
        snap.weather = displayWeather
        snap.temperatureC = shownTemperatureC
        snap.windKmh = shownWindKmh
        snap.poeticCaption = WorldCatalog.poeticCaptionKey(for: activeWorldID, weather: displayWeather)
        store.selectedWorldID = activeWorldID
        store.saveSnapshot(snap)

        if let rendered = sceneController.captureWidgetSnapshot(for: activeWorldID, atmosphere: atmosphere) {
            store.saveRenderedImage(rendered, for: activeWorldID)
        }
        WidgetCenter.shared.reloadAllTimelines()
        if showFeedback {
            showToast(L10n.string("Synced! Home Screen → Edit → + → PocketSky"))
        }
    }

    private func showToast(_ text: String) {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            toastMessage = text
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toastMessage = nil
            }
        }
    }

    private func hapticLight() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
    }
}
