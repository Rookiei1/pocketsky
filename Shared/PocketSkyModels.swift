import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Localization Helper (9 Mandatory Native Languages)

public enum L10n {
    public static let supportedLocales: [String] = [
        "en", "zh-Hans", "zh-Hant", "ja", "ko", "ar", "es", "fr", "de"
    ]

    public static func string(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: key, table: nil)
    }

    public static func format(_ key: String, _ args: CVarArg...) -> String {
        String(format: string(key), locale: Locale.current, arguments: args)
    }
}

// MARK: - Core Domain Types (7 Global 3D Diorama Worlds)

public enum DioramaWorldID: String, CaseIterable, Codable, Identifiable, Sendable {
    case tokyo
    case london
    case arabia
    case newYork
    case zermatt
    case peggysCove
    case kyoto

    public var id: String { rawValue }

    public var englishName: String {
        switch self {
        case .tokyo: return "Tokyo"
        case .london: return "London"
        case .arabia: return "Riyadh"
        case .newYork: return "New York"
        case .zermatt: return "Zermatt"
        case .peggysCove: return "Peggy's Cove"
        case .kyoto: return "Kyoto"
        }
    }

    public var displayName: String {
        L10n.string(englishName)
    }

    public var themeSubtitle: String {
        switch self {
        case .tokyo: return L10n.string("Neon Rain Crossing")
        case .london: return L10n.string("Big Ben & Thames")
        case .arabia: return L10n.string("Arabian Oasis & Spire")
        case .newYork: return L10n.string("Midtown Art Deco")
        case .zermatt: return L10n.string("Alpine Snow Chalet")
        case .peggysCove: return L10n.string("Storm Lighthouse")
        case .kyoto: return L10n.string("Sakura Koi Shrine")
        }
    }

    public var englishCountry: String {
        switch self {
        case .tokyo: return "Japan"
        case .london: return "United Kingdom"
        case .arabia: return "Saudi Arabia"
        case .newYork: return "United States"
        case .zermatt: return "Switzerland"
        case .peggysCove: return "Canada"
        case .kyoto: return "Japan"
        }
    }

    public var country: String {
        L10n.string(englishCountry)
    }

    public var latitude: Double {
        switch self {
        case .tokyo: return 35.6762
        case .london: return 51.5072
        case .arabia: return 24.7136
        case .newYork: return 40.7128
        case .zermatt: return 46.0207
        case .peggysCove: return 44.4917
        case .kyoto: return 35.0116
        }
    }

    public var longitude: Double {
        switch self {
        case .tokyo: return 139.6503
        case .london: return -0.1276
        case .arabia: return 46.6753
        case .newYork: return -74.0060
        case .zermatt: return 7.7491
        case .peggysCove: return -63.9181
        case .kyoto: return 135.7681
        }
    }

    public var timeZoneIdentifier: String {
        switch self {
        case .tokyo, .kyoto: return "Asia/Tokyo"
        case .london: return "Europe/London"
        case .arabia: return "Asia/Riyadh"
        case .newYork: return "America/New_York"
        case .zermatt: return "Europe/Zurich"
        case .peggysCove: return "America/Halifax"
        }
    }

    public var next: DioramaWorldID {
        let all = DioramaWorldID.allCases
        guard let idx = all.firstIndex(of: self) else { return .tokyo }
        return all[(idx + 1) % all.count]
    }

    public var previous: DioramaWorldID {
        let all = DioramaWorldID.allCases
        guard let idx = all.firstIndex(of: self) else { return .tokyo }
        return all[(idx - 1 + all.count) % all.count]
    }
}

/// Controls whether a 3D world displays the user's OWN local weather or the world's real city weather.
public enum WeatherFeedMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case localWeather
    case cityLive
    case sandbox

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .localWeather: return L10n.string("My Weather")
        case .cityLive: return L10n.string("City Live")
        case .sandbox: return L10n.string("Sandbox")
        }
    }
}

public struct CityPreset: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let country: String
    public let regionTag: String
    public let latitude: Double
    public let longitude: Double
    public let timeZoneIdentifier: String
    public let recommendedWorld: DioramaWorldID

    public var localizedName: String { L10n.string(name) }
    public var localizedCountry: String { L10n.string(country) }
    public var localizedRegionTag: String { L10n.string(regionTag) }

    public init(
        id: String,
        name: String,
        country: String,
        regionTag: String,
        latitude: Double,
        longitude: Double,
        timeZoneIdentifier: String,
        recommendedWorld: DioramaWorldID
    ) {
        self.id = id
        self.name = name
        self.country = country
        self.regionTag = regionTag
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneIdentifier = timeZoneIdentifier
        self.recommendedWorld = recommendedWorld
    }
}

public enum GlobalCityDirectory {
    public static let majorCities: [CityPreset] = [
        // Middle East & Gulf
        CityPreset(id: "riyadh", name: "Riyadh", country: "Saudi Arabia", regionTag: "Middle East", latitude: 24.7136, longitude: 46.6753, timeZoneIdentifier: "Asia/Riyadh", recommendedWorld: .arabia),
        CityPreset(id: "jeddah", name: "Jeddah", country: "Saudi Arabia", regionTag: "Middle East", latitude: 21.4858, longitude: 39.1925, timeZoneIdentifier: "Asia/Riyadh", recommendedWorld: .arabia),
        CityPreset(id: "dubai", name: "Dubai", country: "UAE", regionTag: "Middle East", latitude: 25.2048, longitude: 55.2708, timeZoneIdentifier: "Asia/Dubai", recommendedWorld: .arabia),
        CityPreset(id: "doha", name: "Doha", country: "Qatar", regionTag: "Middle East", latitude: 25.2854, longitude: 51.5310, timeZoneIdentifier: "Asia/Qatar", recommendedWorld: .arabia),

        // Europe
        CityPreset(id: "london", name: "London", country: "United Kingdom", regionTag: "Europe", latitude: 51.5072, longitude: -0.1276, timeZoneIdentifier: "Europe/London", recommendedWorld: .london),
        CityPreset(id: "paris", name: "Paris", country: "France", regionTag: "Europe", latitude: 48.8566, longitude: 2.3522, timeZoneIdentifier: "Europe/Paris", recommendedWorld: .london),
        CityPreset(id: "zermatt", name: "Zermatt", country: "Switzerland", regionTag: "Europe", latitude: 46.0207, longitude: 7.7491, timeZoneIdentifier: "Europe/Zurich", recommendedWorld: .zermatt),
        CityPreset(id: "zurich", name: "Zurich", country: "Switzerland", regionTag: "Europe", latitude: 47.3769, longitude: 8.5417, timeZoneIdentifier: "Europe/Zurich", recommendedWorld: .zermatt),

        // North America
        CityPreset(id: "new-york", name: "New York", country: "United States", regionTag: "Americas", latitude: 40.7128, longitude: -74.0060, timeZoneIdentifier: "America/New_York", recommendedWorld: .newYork),
        CityPreset(id: "san-francisco", name: "San Francisco", country: "United States", regionTag: "Americas", latitude: 37.7749, longitude: -122.4194, timeZoneIdentifier: "America/Los_Angeles", recommendedWorld: .newYork),
        CityPreset(id: "los-angeles", name: "Los Angeles", country: "United States", regionTag: "Americas", latitude: 34.0522, longitude: -118.2437, timeZoneIdentifier: "America/Los_Angeles", recommendedWorld: .newYork),
        CityPreset(id: "peggys-cove", name: "Peggy's Cove", country: "Canada", regionTag: "Americas", latitude: 44.4917, longitude: -63.9181, timeZoneIdentifier: "America/Halifax", recommendedWorld: .peggysCove),

        // Asia-Pacific
        CityPreset(id: "tokyo", name: "Tokyo", country: "Japan", regionTag: "Asia-Pacific", latitude: 35.6762, longitude: 139.6503, timeZoneIdentifier: "Asia/Tokyo", recommendedWorld: .tokyo),
        CityPreset(id: "kyoto", name: "Kyoto", country: "Japan", regionTag: "Asia-Pacific", latitude: 35.0116, longitude: 135.7681, timeZoneIdentifier: "Asia/Tokyo", recommendedWorld: .kyoto),
        CityPreset(id: "seoul", name: "Seoul", country: "South Korea", regionTag: "Asia-Pacific", latitude: 37.5665, longitude: 126.9780, timeZoneIdentifier: "Asia/Seoul", recommendedWorld: .tokyo),
        CityPreset(id: "singapore", name: "Singapore", country: "Singapore", regionTag: "Asia-Pacific", latitude: 1.3521, longitude: 103.8198, timeZoneIdentifier: "Asia/Singapore", recommendedWorld: .tokyo),
        CityPreset(id: "sydney", name: "Sydney", country: "Australia", regionTag: "Asia-Pacific", latitude: -33.8688, longitude: 151.2093, timeZoneIdentifier: "Australia/Sydney", recommendedWorld: .peggysCove)
    ]

    public static func preset(id: String) -> CityPreset? {
        majorCities.first { $0.id == id }
    }
}

public enum WeatherKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case clear
    case rain
    case snow
    case gale

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .clear: return L10n.string("Clear")
        case .rain: return L10n.string("Rain")
        case .snow: return L10n.string("Snow")
        case .gale: return L10n.string("Gale")
        }
    }

    public var sfSymbol: String {
        switch self {
        case .clear: return "sun.max.fill"
        case .rain: return "cloud.rain.fill"
        case .snow: return "snowflake"
        case .gale: return "wind"
        }
    }

    public func sfSymbol(isNight: Bool) -> String {
        if self == .clear && isNight {
            return "moon.stars.fill"
        }
        return sfSymbol
    }

    public func shortLabel(hour: Double) -> String {
        let isNight = hour < 6.0 || hour >= 19.5
        switch self {
        case .clear: return L10n.string(isNight ? "Clear Night" : "Clear Sky")
        case .rain: return L10n.string(isNight ? "Neon Rain" : "Light Rain")
        case .snow: return L10n.string("Snowfall")
        case .gale: return L10n.string("Coastal Gale")
        }
    }
}

public enum WeatherDataSource: String, Codable, Sendable {
    case appleWeatherKit
    case openMeteo
    case preview

    public var badgeLabel: String {
        switch self {
        case .appleWeatherKit: return L10n.string("Apple Weather")
        case .openMeteo: return L10n.string("Live Weather")
        case .preview: return L10n.string("Showcase Mode")
        }
    }
}

public struct HourlyPoint: Codable, Hashable, Identifiable, Sendable {
    public var id: Int { Int((hour * 10).rounded()) }
    public let hour: Double
    public let temperatureC: Int
    public let weather: WeatherKind
    public let windKmh: Int

    public init(hour: Double, temperatureC: Int, weather: WeatherKind, windKmh: Int) {
        self.hour = hour
        self.temperatureC = temperatureC
        self.weather = weather
        self.windKmh = windKmh
    }
}

public struct DailyPoint: Codable, Hashable, Identifiable, Sendable {
    public var id: String { weekdayFull }
    public let weekdayShort: String
    public let weekdayFull: String
    public let highC: Int
    public let lowC: Int
    public let weather: WeatherKind
    public let snowCm: Int
    public let sampleHour: Double

    public init(
        weekdayShort: String,
        weekdayFull: String,
        highC: Int,
        lowC: Int,
        weather: WeatherKind,
        snowCm: Int,
        sampleHour: Double
    ) {
        self.weekdayShort = weekdayShort
        self.weekdayFull = weekdayFull
        self.highC = highC
        self.lowC = lowC
        self.weather = weather
        self.snowCm = snowCm
        self.sampleHour = sampleHour
    }
}

public struct WorldWeatherSnapshot: Codable, Hashable, Sendable {
    public var worldID: DioramaWorldID
    public var cityName: String
    public var country: String
    public var temperatureC: Int
    public var weather: WeatherKind
    public var windKmh: Int
    public var windDirectionDeg: Double
    public var snowDepthCm: Int
    public var localHour: Double
    public var poeticCaption: String
    public var hourly: [HourlyPoint]
    public var daily: [DailyPoint]
    public var source: WeatherDataSource
    public var attributionURLString: String
    public var updatedAt: Date
    public var drivenByLocalCity: String?

    public var localizedCityName: String {
        L10n.string(cityName)
    }

    public var isDrivenByLocalWeather: Bool {
        drivenByLocalCity != nil
    }

    public var localizedWeatherCityName: String {
        if let localCity = drivenByLocalCity {
            return L10n.string(localCity)
        }
        return localizedCityName
    }

    public var localizedPoeticCaption: String {
        if let localCity = drivenByLocalCity {
            return L10n.format("%1$@ weather · %2$@", L10n.string(localCity), WorldCatalog.poeticCaption(for: worldID, weather: weather))
        }
        return L10n.string(poeticCaption)
    }

    public init(
        worldID: DioramaWorldID,
        cityName: String,
        country: String,
        temperatureC: Int,
        weather: WeatherKind,
        windKmh: Int,
        windDirectionDeg: Double,
        snowDepthCm: Int,
        localHour: Double,
        poeticCaption: String,
        hourly: [HourlyPoint],
        daily: [DailyPoint],
        source: WeatherDataSource,
        attributionURLString: String = "https://weatherkit.apple.com/legal-attribution.html",
        updatedAt: Date = Date(),
        drivenByLocalCity: String? = nil
    ) {
        self.worldID = worldID
        self.cityName = cityName
        self.country = country
        self.temperatureC = temperatureC
        self.weather = weather
        self.windKmh = windKmh
        self.windDirectionDeg = windDirectionDeg
        self.snowDepthCm = snowDepthCm
        self.localHour = localHour
        self.poeticCaption = poeticCaption
        self.hourly = hourly
        self.daily = daily
        self.source = source
        self.attributionURLString = attributionURLString
        self.updatedAt = updatedAt
        self.drivenByLocalCity = drivenByLocalCity
    }
}

// MARK: - Catalog & Formatting Helpers

public enum WorldCatalog {
    public static func poeticCaptionKey(for world: DioramaWorldID, weather: WeatherKind) -> String {
        switch (world, weather) {
        case (.tokyo, .clear): return "Crisp skyline, glowing streets"
        case (.tokyo, .rain): return "Easing off before dawn"
        case (.tokyo, .snow): return "Quiet flakes over the crossing"
        case (.tokyo, .gale): return "Gusty showers across the neon strip"

        case (.london, .clear): return "Golden light over Westminster"
        case (.london, .rain): return "Classic drizzle by Big Ben"
        case (.london, .snow): return "Soft snow along the Thames"
        case (.london, .gale): return "Brisk wind sweeping the bridge"

        case (.arabia, .clear): return "Warm desert stars above the spire"
        case (.arabia, .rain): return "Rare desert rain shimmering on sand"
        case (.arabia, .snow): return "Surreal frost over golden dunes"
        case (.arabia, .gale): return "Warm desert breeze through the palms"

        case (.newYork, .clear): return "Clear skyline, cabs humming below"
        case (.newYork, .rain): return "Neon reflections on Midtown asphalt"
        case (.newYork, .snow): return "Winter hush over Fifth Avenue"
        case (.newYork, .gale): return "Wind tunneling down the avenue"

        case (.zermatt, .clear): return "Clear and cold, alpine stillness"
        case (.zermatt, .rain): return "Sleet tapping on timber eaves"
        case (.zermatt, .snow): return "Fresh powder, cabin hearth lit"
        case (.zermatt, .gale): return "Alpine squall over the ridge"

        case (.peggysCove, .clear): return "Calm swell, beacon steady"
        case (.peggysCove, .rain): return "Coastal rain sweeping the rocks"
        case (.peggysCove, .snow): return "Sea spray freezing on granite"
        case (.peggysCove, .gale): return "Gale. Tie the boat down"

        case (.kyoto, .clear): return "Petals drifting at golden hour"
        case (.kyoto, .rain): return "Soft rain on the koi pond"
        case (.kyoto, .snow): return "Silent blossoms under winter frost"
        case (.kyoto, .gale): return "Blossom wind through the Torii"
        }
    }

    public static func poeticCaption(for world: DioramaWorldID, weather: WeatherKind) -> String {
        L10n.string(poeticCaptionKey(for: world, weather: weather))
    }

    public static func localizedWeekdayFull(_ englishWeekday: String) -> String {
        L10n.string(englishWeekday)
    }

    public static func localizedWeekdayShort(forFull englishWeekday: String, fallback: String) -> String {
        switch englishWeekday {
        case "Monday": return L10n.string("weekday.short.mon")
        case "Tuesday": return L10n.string("weekday.short.tue")
        case "Wednesday": return L10n.string("weekday.short.wed")
        case "Thursday": return L10n.string("weekday.short.thu")
        case "Friday": return L10n.string("weekday.short.fri")
        case "Saturday": return L10n.string("weekday.short.sat")
        case "Sunday": return L10n.string("weekday.short.sun")
        default: return fallback
        }
    }

    public static func defaultSnapshot(for world: DioramaWorldID) -> WorldWeatherSnapshot {
        switch world {
        case .tokyo:
            return WorldWeatherSnapshot(
                worldID: .tokyo,
                cityName: "Tokyo",
                country: "Japan",
                temperatureC: 10,
                weather: .rain,
                windKmh: 18,
                windDirectionDeg: 35,
                snowDepthCm: 0,
                localHour: 2.5,
                poeticCaption: poeticCaptionKey(for: .tokyo, weather: .rain),
                hourly: syntheticHourly(baseTemp: 10, baseWeather: .rain, baseWind: 18),
                daily: defaultWeekly(baseTemp: 12, weather: .rain),
                source: .preview
            )
        case .london:
            return WorldWeatherSnapshot(
                worldID: .london,
                cityName: "London",
                country: "United Kingdom",
                temperatureC: 9,
                weather: .rain,
                windKmh: 24,
                windDirectionDeg: 245,
                snowDepthCm: 0,
                localHour: 18.4,
                poeticCaption: poeticCaptionKey(for: .london, weather: .rain),
                hourly: syntheticHourly(baseTemp: 9, baseWeather: .rain, baseWind: 24),
                daily: defaultWeekly(baseTemp: 10, weather: .rain),
                source: .preview
            )
        case .arabia:
            return WorldWeatherSnapshot(
                worldID: .arabia,
                cityName: "Riyadh",
                country: "Saudi Arabia",
                temperatureC: 27,
                weather: .clear,
                windKmh: 15,
                windDirectionDeg: 115,
                snowDepthCm: 0,
                localHour: 17.8,
                poeticCaption: poeticCaptionKey(for: .arabia, weather: .clear),
                hourly: syntheticHourly(baseTemp: 27, baseWeather: .clear, baseWind: 15),
                daily: defaultWeekly(baseTemp: 29, weather: .clear),
                source: .preview
            )
        case .newYork:
            return WorldWeatherSnapshot(
                worldID: .newYork,
                cityName: "New York",
                country: "United States",
                temperatureC: 7,
                weather: .clear,
                windKmh: 19,
                windDirectionDeg: 295,
                snowDepthCm: 0,
                localHour: 20.5,
                poeticCaption: poeticCaptionKey(for: .newYork, weather: .clear),
                hourly: syntheticHourly(baseTemp: 7, baseWeather: .clear, baseWind: 19),
                daily: defaultWeekly(baseTemp: 8, weather: .clear),
                source: .preview
            )
        case .zermatt:
            return WorldWeatherSnapshot(
                worldID: .zermatt,
                cityName: "Zermatt",
                country: "Switzerland",
                temperatureC: -6,
                weather: .snow,
                windKmh: 22,
                windDirectionDeg: 310,
                snowDepthCm: 31,
                localHour: 19.5,
                poeticCaption: "Clear and cold, minus 6",
                hourly: syntheticHourly(baseTemp: -6, baseWeather: .snow, baseWind: 22),
                daily: [
                    DailyPoint(weekdayShort: "M", weekdayFull: "Monday", highC: 4, lowC: -2, weather: .clear, snowCm: 0, sampleHour: 13.5),
                    DailyPoint(weekdayShort: "T", weekdayFull: "Tuesday", highC: 2, lowC: -4, weather: .snow, snowCm: 8, sampleHour: 15.0),
                    DailyPoint(weekdayShort: "W", weekdayFull: "Wednesday", highC: 0, lowC: -5, weather: .snow, snowCm: 14, sampleHour: 17.5),
                    DailyPoint(weekdayShort: "T", weekdayFull: "Thursday", highC: -4, lowC: -9, weather: .snow, snowCm: 22, sampleHour: 19.0),
                    DailyPoint(weekdayShort: "F", weekdayFull: "Friday", highC: -6, lowC: -12, weather: .snow, snowCm: 31, sampleHour: 19.5),
                    DailyPoint(weekdayShort: "S", weekdayFull: "Saturday", highC: -1, lowC: -7, weather: .clear, snowCm: 28, sampleHour: 16.8),
                    DailyPoint(weekdayShort: "S", weekdayFull: "Sunday", highC: 5, lowC: -1, weather: .clear, snowCm: 24, sampleHour: 11.5)
                ],
                source: .preview
            )
        case .peggysCove:
            return WorldWeatherSnapshot(
                worldID: .peggysCove,
                cityName: "Peggy's Cove",
                country: "Canada",
                temperatureC: 6,
                weather: .gale,
                windKmh: 77,
                windDirectionDeg: 42,
                snowDepthCm: 0,
                localHour: 21.0,
                poeticCaption: poeticCaptionKey(for: .peggysCove, weather: .gale),
                hourly: [
                    HourlyPoint(hour: 15, temperatureC: 8, weather: .rain, windKmh: 48),
                    HourlyPoint(hour: 18, temperatureC: 7, weather: .gale, windKmh: 64),
                    HourlyPoint(hour: 21, temperatureC: 6, weather: .gale, windKmh: 77),
                    HourlyPoint(hour: 0, temperatureC: 5, weather: .rain, windKmh: 52)
                ],
                daily: defaultWeekly(baseTemp: 7, weather: .gale),
                source: .preview
            )
        case .kyoto:
            return WorldWeatherSnapshot(
                worldID: .kyoto,
                cityName: "Kyoto",
                country: "Japan",
                temperatureC: 18,
                weather: .clear,
                windKmh: 11,
                windDirectionDeg: 140,
                snowDepthCm: 0,
                localHour: 17.2,
                poeticCaption: poeticCaptionKey(for: .kyoto, weather: .clear),
                hourly: syntheticHourly(baseTemp: 18, baseWeather: .clear, baseWind: 11),
                daily: defaultWeekly(baseTemp: 19, weather: .clear),
                source: .preview
            )
        }
    }

    public static func syntheticHourly(baseTemp: Int, baseWeather: WeatherKind, baseWind: Int) -> [HourlyPoint] {
        (0..<24).map { h in
            let swing = Int((sin((Double(h) - 8.0) / 24.0 * .pi * 2.0) * 3.5).rounded())
            return HourlyPoint(hour: Double(h), temperatureC: baseTemp + swing, weather: baseWeather, windKmh: baseWind)
        }
    }

    public static func defaultWeekly(baseTemp: Int, weather: WeatherKind) -> [DailyPoint] {
        let days: [(String, String, Int)] = [
            ("M", "Monday", 1), ("T", "Tuesday", 0), ("W", "Wednesday", -1),
            ("T", "Thursday", -2), ("F", "Friday", 0), ("S", "Saturday", 2), ("S", "Sunday", 3)
        ]
        return days.map { short, full, delta in
            DailyPoint(
                weekdayShort: short,
                weekdayFull: full,
                highC: baseTemp + delta,
                lowC: baseTemp + delta - 6,
                weather: weather,
                snowCm: weather == .snow ? 18 : 0,
                sampleHour: 14.0
            )
        }
    }

    public static func formatHour12(_ hour: Double) -> String {
        let wrapped = hour.truncatingRemainder(dividingBy: 24.0)
        let positive = wrapped < 0 ? wrapped + 24.0 : wrapped
        let totalMinutes = Int((positive * 60.0).rounded()) % (24 * 60)
        let hh = totalMinutes / 60
        let mm = totalMinutes % 60
        let ampm = hh >= 12 ? "PM" : "AM"
        let h12 = hh % 12 == 0 ? 12 : hh % 12
        return String(format: "%d:%02d %@", h12, mm, ampm)
    }

    public static func formatHourLocalized(_ hour: Double, locale: Locale = .current) -> String {
        if locale.language.languageCode?.identifier == "en" {
            return formatHour12(hour)
        }
        let wrapped = hour.truncatingRemainder(dividingBy: 24.0)
        let positive = wrapped < 0 ? wrapped + 24.0 : wrapped
        let totalMinutes = Int((positive * 60.0).rounded()) % (24 * 60)
        let hh = totalMinutes / 60
        let mm = totalMinutes % 60
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let comps = DateComponents(year: 2026, month: 1, day: 1, hour: hh, minute: mm)
        guard let date = cal.date(from: comps) else {
            return formatHour12(hour)
        }
        let fmt = DateFormatter()
        fmt.calendar = cal
        fmt.timeZone = cal.timeZone
        fmt.locale = locale
        fmt.dateStyle = .none
        fmt.timeStyle = .short
        return fmt.string(from: date)
    }

    public static func temperatureForHour(baseTemp: Int, hour: Double, hourly: [HourlyPoint]) -> Int {
        if !hourly.isEmpty {
            let wrapped = ((hour.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
            if let nearest = hourly.min(by: { abs($0.hour - wrapped) < abs($1.hour - wrapped) }) {
                return nearest.temperatureC
            }
        }
        let swing = sin((hour - 8.0) / 24.0 * .pi * 2.0) * 3.5
        return Int((Double(baseTemp) + swing).rounded())
    }
}

// MARK: - 24-Hour Atmospheric Sky & Lighting Palette

public struct RGBColor: Sendable, Equatable {
    public let r: Double
    public let g: Double
    public let b: Double

    public init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    public init(hex: UInt32) {
        self.r = Double((hex >> 16) & 0xFF) / 255.0
        self.g = Double((hex >> 8) & 0xFF) / 255.0
        self.b = Double(hex & 0xFF) / 255.0
    }

    public func mixed(with other: RGBColor, t: Double) -> RGBColor {
        let clamped = max(0.0, min(1.0, t))
        return RGBColor(
            r: r + (other.r - r) * clamped,
            g: g + (other.g - g) * clamped,
            b: b + (other.b - b) * clamped
        )
    }

    public var swiftUIColor: Color {
        Color(red: r, green: g, blue: b)
    }

    #if canImport(UIKit)
    public var uiColor: UIColor {
        UIColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1.0)
    }
    #endif
}

public struct AtmosphereState: Sendable, Equatable {
    public let topRGB: RGBColor
    public let bottomRGB: RGBColor
    public let sunRGB: RGBColor
    public let ambientRGB: RGBColor
    public let cloudRGB: RGBColor
    public let cloudScale: Double
    public let windStrength: Double
    public let nightFactor: Double
    public let weather: WeatherKind
    public let hour: Double

    private struct SkyKeyframe {
        let h: Double
        let top: RGBColor
        let bot: RGBColor
        let sun: RGBColor
        let amb: RGBColor
        let night: Double
    }

    private static let keyframes: [SkyKeyframe] = [
        SkyKeyframe(h: 0.0,  top: RGBColor(hex: 0x0C1026), bot: RGBColor(hex: 0x1E1C42), sun: RGBColor(hex: 0x7D98E8), amb: RGBColor(hex: 0x3B4275), night: 1.0),
        SkyKeyframe(h: 5.0,  top: RGBColor(hex: 0x181C3E), bot: RGBColor(hex: 0x463868), sun: RGBColor(hex: 0xB592D6), amb: RGBColor(hex: 0x4C467A), night: 0.85),
        SkyKeyframe(h: 6.5,  top: RGBColor(hex: 0x385796), bot: RGBColor(hex: 0xF29C79), sun: RGBColor(hex: 0xFFB478), amb: RGBColor(hex: 0x8C7EA8), night: 0.30),
        SkyKeyframe(h: 9.5,  top: RGBColor(hex: 0x3A7BD5), bot: RGBColor(hex: 0x9AD0F5), sun: RGBColor(hex: 0xFFF5DE), amb: RGBColor(hex: 0x9BC4ED), night: 0.0),
        SkyKeyframe(h: 13.0, top: RGBColor(hex: 0x2B6CD1), bot: RGBColor(hex: 0x8BCBF2), sun: RGBColor(hex: 0xFFFFFF), amb: RGBColor(hex: 0xA4CEFA), night: 0.0),
        SkyKeyframe(h: 16.5, top: RGBColor(hex: 0x3E6CB3), bot: RGBColor(hex: 0xF0B889), sun: RGBColor(hex: 0xFFD394), amb: RGBColor(hex: 0x9EA2C4), night: 0.10),
        SkyKeyframe(h: 18.5, top: RGBColor(hex: 0x2E2B5F), bot: RGBColor(hex: 0xD96B6B), sun: RGBColor(hex: 0xFF7D5C), amb: RGBColor(hex: 0x7A5A82), night: 0.55),
        SkyKeyframe(h: 20.5, top: RGBColor(hex: 0x16193B), bot: RGBColor(hex: 0x392F63), sun: RGBColor(hex: 0x8EA4EB), amb: RGBColor(hex: 0x49477D), night: 0.92),
        SkyKeyframe(h: 24.0, top: RGBColor(hex: 0x0C1026), bot: RGBColor(hex: 0x1E1C42), sun: RGBColor(hex: 0x7D98E8), amb: RGBColor(hex: 0x3B4275), night: 1.0)
    ]

    public static func compute(hour: Double, weather: WeatherKind, world: DioramaWorldID? = nil) -> AtmosphereState {
        let wrapped = ((hour.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
        var k0 = keyframes[0]
        var k1 = keyframes[1]
        for idx in 0..<(keyframes.count - 1) {
            if wrapped >= keyframes[idx].h && wrapped <= keyframes[idx + 1].h {
                k0 = keyframes[idx]
                k1 = keyframes[idx + 1]
                break
            }
        }
        let span = max(0.001, k1.h - k0.h)
        let f = (wrapped - k0.h) / span

        var top = k0.top.mixed(with: k1.top, t: f)
        var bot = k0.bot.mixed(with: k1.bot, t: f)
        let sun = k0.sun.mixed(with: k1.sun, t: f)
        let amb = k0.amb.mixed(with: k1.amb, t: f)
        let night = k0.night + (k1.night - k0.night) * f

        // Subtle warm desert amber atmosphere tint for Arabian world
        if world == .arabia && weather == .clear {
            top = top.mixed(with: RGBColor(hex: 0x2A1F47), t: night * 0.25)
            bot = bot.mixed(with: RGBColor(hex: 0xE6A15C), t: (1.0 - night) * 0.32)
        }

        let tintTop: RGBColor
        let tintBot: RGBColor
        let mixAmount: Double
        let cloudDay: RGBColor
        let cloudNight: RGBColor
        let cloudScale: Double
        let windStrength: Double

        switch weather {
        case .clear:
            tintTop = RGBColor(hex: 0xFFFFFF); tintBot = RGBColor(hex: 0xFFFFFF); mixAmount = 0.0
            cloudDay = RGBColor(hex: 0xF5F8FF); cloudNight = RGBColor(hex: 0x3F476B)
            cloudScale = world == .arabia ? 0.45 : 0.68; windStrength = 0.15
        case .rain:
            tintTop = RGBColor(hex: 0x141936); tintBot = RGBColor(hex: 0x2C2C57); mixAmount = 0.48
            cloudDay = RGBColor(hex: 0x67749C); cloudNight = RGBColor(hex: 0x2A3052)
            cloudScale = 1.05; windStrength = 0.45
        case .snow:
            tintTop = RGBColor(hex: 0x2E2B59); tintBot = RGBColor(hex: 0x65598A); mixAmount = 0.42
            cloudDay = RGBColor(hex: 0xB7BDD9); cloudNight = RGBColor(hex: 0x575882)
            cloudScale = 0.96; windStrength = 0.35
        case .gale:
            tintTop = RGBColor(hex: 0x0C2138); tintBot = RGBColor(hex: 0x1A4263); mixAmount = 0.62
            cloudDay = RGBColor(hex: 0x4C6582); cloudNight = RGBColor(hex: 0x1C334F)
            cloudScale = 1.22; windStrength = 1.0
        }

        top = top.mixed(with: tintTop, t: mixAmount)
        bot = bot.mixed(with: tintBot, t: mixAmount)
        let cloud = cloudDay.mixed(with: cloudNight, t: night * 0.78)

        return AtmosphereState(
            topRGB: top,
            bottomRGB: bot,
            sunRGB: sun,
            ambientRGB: amb,
            cloudRGB: cloud,
            cloudScale: cloudScale,
            windStrength: windStrength,
            nightFactor: night,
            weather: weather,
            hour: wrapped
        )
    }
}
