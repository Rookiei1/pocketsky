import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct PocketSkyWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WorldWeatherSnapshot
    let renderedImage: UIImage?
}

struct PocketSkyTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PocketSkyWidgetEntry {
        PocketSkyWidgetEntry(
            date: Date(),
            snapshot: WorldCatalog.defaultSnapshot(for: .tokyo),
            renderedImage: nil
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (PocketSkyWidgetEntry) -> Void) {
        completion(loadCurrentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PocketSkyWidgetEntry>) -> Void) {
        let entry = loadCurrentEntry()
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func loadCurrentEntry() -> PocketSkyWidgetEntry {
        let store = SharedSnapshotStore.shared
        let worldID = store.selectedWorldID
        let snapshot = store.loadSnapshot(for: worldID)
        let image = store.loadRenderedImage(for: worldID)
        return PocketSkyWidgetEntry(date: Date(), snapshot: snapshot, renderedImage: image)
    }
}

struct PocketSkyWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PocketSkyWidgetEntry

    private var env: AtmosphereState {
        AtmosphereState.compute(hour: entry.snapshot.localHour, weather: entry.snapshot.weather, world: entry.snapshot.worldID)
    }

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemMedium:
            mediumView
        case .accessoryRectangular:
            lockScreenView
        default:
            smallView
        }
    }

    private var dioramaBackdrop: some View {
        ZStack {
            LinearGradient(
                colors: [env.topRGB.swiftUIColor, env.bottomRGB.swiftUIColor],
                startPoint: .top,
                endPoint: .bottom
            )
            if let img = entry.renderedImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                // Stylized isometric miniature fallback before first live snapshot
                VStack(spacing: 4) {
                    Image(systemName: entry.snapshot.weather.sfSymbol(isNight: env.nightFactor > 0.55))
                        .font(.system(size: 34, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .shadow(color: .white.opacity(0.45), radius: 8)
                }
            }
        }
    }

    private var smallView: some View {
        ZStack {
            dioramaBackdrop
            LinearGradient(
                colors: [Color.black.opacity(0.42), Color.clear, Color.black.opacity(0.65)],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading) {
                HStack(alignment: .firstTextBaseline) {
                    Text(entry.snapshot.localizedWeatherCityName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer()
                    Text("\(entry.snapshot.temperatureC)°")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                }
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: entry.snapshot.weather.sfSymbol(isNight: env.nightFactor > 0.55))
                        .font(.system(size: 11))
                    Text(entry.snapshot.isDrivenByLocalWeather
                         ? "\(entry.snapshot.weather.shortLabel(hour: entry.snapshot.localHour)) · \(entry.snapshot.worldID.displayName)"
                         : entry.snapshot.weather.shortLabel(hour: entry.snapshot.localHour))
                        .font(.system(size: 10.5, weight: .medium))
                        .lineLimit(1)
                }
                .foregroundStyle(Color.white.opacity(0.9))
            }
            .padding(12)
        }
        .widgetURL(URL(string: "pocketsky://\(entry.snapshot.worldID.rawValue)"))
        .containerBackground(for: .widget) {
            env.topRGB.swiftUIColor
        }
    }

    private var mediumView: some View {
        HStack(spacing: 0) {
            ZStack {
                dioramaBackdrop
            }
            .frame(width: 136)
            .clipped()

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.snapshot.localizedWeatherCityName)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(entry.snapshot.isDrivenByLocalWeather
                             ? L10n.format("3D: %@", entry.snapshot.worldID.displayName)
                             : entry.snapshot.localizedPoeticCaption)
                            .font(.system(size: 10.5))
                            .foregroundStyle(Color.white.opacity(0.75))
                            .lineLimit(1)
                    }
                    Spacer()
                    Text("\(entry.snapshot.temperatureC)°")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                }

                HStack(spacing: 6) {
                    ForEach([0, 3, 6, 9], id: \.self) { offset in
                        let hTemp = WorldCatalog.temperatureForHour(
                            baseTemp: entry.snapshot.temperatureC,
                            hour: entry.snapshot.localHour + Double(offset),
                            hourly: entry.snapshot.hourly
                        )
                        VStack(spacing: 2) {
                            Text(offset == 0 ? L10n.string("Now") : L10n.format("+%lldh", offset))
                                .font(.system(size: 9.5))
                                .foregroundStyle(Color.white.opacity(0.6))
                            Text("\(hTemp)°")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                HStack {
                    Text(" Weather")
                        .font(.system(size: 9.5))
                        .foregroundStyle(Color.white.opacity(0.5))
                    Spacer()
                    Button(intent: CycleWorldIntent()) {
                        Label(L10n.string("Next World"), systemImage: "arrow.triangle.2.circlepath")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.18), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                LinearGradient(
                    colors: [env.topRGB.swiftUIColor.opacity(0.95), env.bottomRGB.swiftUIColor.opacity(0.95)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
        .widgetURL(URL(string: "pocketsky://\(entry.snapshot.worldID.rawValue)"))
        .containerBackground(for: .widget) {
            env.topRGB.swiftUIColor
        }
    }

    private var lockScreenView: some View {
        HStack(spacing: 8) {
            Image(systemName: entry.snapshot.weather.sfSymbol(isNight: env.nightFactor > 0.55))
                .font(.system(size: 20, weight: .semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.snapshot.localizedWeatherCityName) · \(entry.snapshot.temperatureC)°")
                    .font(.headline)
                    .lineLimit(1)
                Text(entry.snapshot.isDrivenByLocalWeather
                     ? L10n.format("3D: %1$@ · %2$@", entry.snapshot.worldID.displayName, entry.snapshot.weather.shortLabel(hour: entry.snapshot.localHour))
                     : entry.snapshot.localizedPoeticCaption)
                    .font(.caption)
                    .lineLimit(1)
            }
        }
        .widgetURL(URL(string: "pocketsky://\(entry.snapshot.worldID.rawValue)"))
        .containerBackground(for: .widget) {
            Color.clear
        }
    }
}

@main
struct PocketSkyWidgetBundle: WidgetBundle {
    var body: some Widget {
        PocketSkyDioramaWidget()
    }
}

struct PocketSkyDioramaWidget: Widget {
    let kind: String = "PocketSkyDioramaWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PocketSkyTimelineProvider()) { entry in
            PocketSkyWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("PocketSky Diorama")
        .description("Your local weather staged inside any of 7 selectable 3D miniature worlds.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}
