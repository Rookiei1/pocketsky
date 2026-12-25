import Combine
import Foundation
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class PocketSkyViewModel: ObservableObject {
    @Published var activeWorldID: DioramaWorldID = .tokyo
    @Published var snapshots: [DioramaWorldID: WorldWeatherSnapshot] = [:]
    @Published var displayHour: Double = 2.5
    @Published var displayWeather: WeatherKind = .rain
    @Published var zermattSelectedDayIndex: Int = 4
    @Published var peggySelectedSlotIndex: Int = 2

    @Published var isPlayingDay: Bool = false
    @Published var isAudioEnabled: Bool = false
    @Published var isGodModeOverride: Bool = false
    @Published var isSyncingLive: Bool = false
    @Published var isUsingLocalCity: Bool = false
    @Published var localCityLabel: String?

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
        // Launch arguments allow deterministic UI screenshot capture in CI
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-PocketSkyWorld"), idx + 1 < args.count,
           let parsed = DioramaWorldID(rawValue: args[idx + 1]) {
            activeWorldID = parsed
        } else {
            activeWorldID = store.selectedWorldID
        }
        applySnapshotDefaults(for: activeWorldID)
    }

    var currentSnapshot: WorldWeatherSnapshot {
        snapshots[activeWorldID] ?? WorldCatalog.defaultSnapshot(for: activeWorldID)
    }

    var atmosphere: AtmosphereState {
        AtmosphereState.compute(hour: displayHour, weather: displayWeather)
    }

    var shownTemperatureC: Int {
        if activeWorldID == .zermatt, currentSnapshot.daily.indices.contains(zermattSelectedDayIndex), !isGodModeOverride {
            return currentSnapshot.daily[zermattSelectedDayIndex].highC
        }
        return WorldCatalog.temperatureForHour(
            baseTemp: currentSnapshot.temperatureC,
            hour: displayHour,
            hourly: currentSnapshot.hourly
        )
    }

    var shownWindKmh: Int {
        switch displayWeather {
        case .gale: return max(62, currentSnapshot.windKmh)
        case .rain: return max(24, min(48, currentSnapshot.windKmh))
        case .snow: return max(14, min(32, currentSnapshot.windKmh))
        case .clear: return min(18, max(6, currentSnapshot.windKmh))
        }
    }

    var poeticCaption: String {
        if activeWorldID == .zermatt, currentSnapshot.daily.indices.contains(zermattSelectedDayIndex), displayWeather == .clear {
            let hi = currentSnapshot.daily[zermattSelectedDayIndex].highC
            return hi < 0 ? "Clear and cold, minus \(abs(hi))" : "Crisp alpine sun, \(hi)°"
        }
        return WorldCatalog.poeticCaption(for: activeWorldID, weather: displayWeather)
    }

    // MARK: - World Navigation & Controls

    func selectWorld(_ id: DioramaWorldID) {
        stopPlayDay()
        activeWorldID = id
        store.selectedWorldID = id
        isGodModeOverride = false
        applySnapshotDefaults(for: id)
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        hapticLight()
        scheduleWidgetSnapshotSave()
    }

    private func applySnapshotDefaults(for id: DioramaWorldID) {
        let snap = snapshots[id] ?? WorldCatalog.defaultSnapshot(for: id)
        displayHour = snap.localHour
        displayWeather = snap.weather
        if id == .zermatt {
            zermattSelectedDayIndex = min(4, max(0, snap.daily.count - 1))
        } else if id == .peggysCove {
            peggySelectedSlotIndex = 2
        }
    }

    func setWeatherOverride(_ kind: WeatherKind) {
        isGodModeOverride = true
        displayWeather = kind
        audioEngine.updateWeather(kind, isEnabled: isAudioEnabled)
        hapticLight()
        scheduleWidgetSnapshotSave()
    }

    func scrubHour(_ newHour: Double) {
        stopPlayDay()
        displayHour = ((newHour.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
        isGodModeOverride = true
        scheduleWidgetSnapshotSave(delayMs: 300)
    }

    func selectZermattDay(_ idx: Int) {
        guard currentSnapshot.daily.indices.contains(idx) else { return }
        stopPlayDay()
        zermattSelectedDayIndex = idx
        let day = currentSnapshot.daily[idx]
        displayWeather = day.weather
        displayHour = day.sampleHour
        isGodModeOverride = false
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
        var snap = currentSnapshot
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
        showToast(isAudioEnabled ? "Ambient weather audio on" : "Audio muted")
    }

    func triggerEasterEgg() {
        let msg = sceneController.triggerEasterEgg()
        audioEngine.playEasterEggSound(for: activeWorldID, isEnabled: isAudioEnabled)
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
        showToast(msg)
        scheduleWidgetSnapshotSave(delayMs: 260)
    }

    // MARK: - Live WeatherKit & Local City Sync

    func syncAllLiveWeather(force: Bool = false) async {
        // Avoid network jitter during automated screenshot launches
        if ProcessInfo.processInfo.arguments.contains("-PocketSkyShowcaseOnly") {
            scheduleWidgetSnapshotSave(delayMs: 400)
            return
        }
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
                store.saveSnapshot(snap)
            }
        }

        if !isGodModeOverride && !isUsingLocalCity {
            applySnapshotDefaults(for: activeWorldID)
        }
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        scheduleWidgetSnapshotSave(delayMs: 350)
        if force {
            showToast("Synced live weather (\(currentSnapshot.source.badgeLabel))")
        }
    }

    func bindMyLocalCityToCurrentWorld() async {
        isSyncingLive = true
        defer { isSyncingLive = false }
        guard let place = await locationService.requestCurrentPlace() else {
            showToast("Enable Location permission to use your city")
            return
        }
        let snap = await repository.fetchWeather(
            for: activeWorldID,
            customCoordinate: place.coordinate,
            customCityName: place.cityName,
            customCountry: place.country,
            customTimeZone: place.timeZone,
            forceRefresh: true
        )
        snapshots[activeWorldID] = snap
        store.saveSnapshot(snap)
        isUsingLocalCity = true
        localCityLabel = place.cityName
        isGodModeOverride = false
        applySnapshotDefaults(for: activeWorldID)
        audioEngine.updateWeather(displayWeather, isEnabled: isAudioEnabled)
        scheduleWidgetSnapshotSave(delayMs: 300)
        showToast("Showing \(place.cityName) live weather")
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

    func saveCurrentStateToWidgetStore() {
        var snap = currentSnapshot
        snap.localHour = displayHour
        snap.weather = displayWeather
        snap.temperatureC = shownTemperatureC
        snap.windKmh = shownWindKmh
        snap.poeticCaption = poeticCaption
        store.selectedWorldID = activeWorldID
        store.saveSnapshot(snap)

        if let rendered = sceneController.captureWidgetSnapshot(for: activeWorldID, atmosphere: atmosphere) {
            store.saveRenderedImage(rendered, for: activeWorldID)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func showToast(_ text: String) {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            toastMessage = text
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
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
