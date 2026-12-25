import CoreLocation
import Foundation
import WeatherKit

final class WeatherRepository {
    static let shared = WeatherRepository()

    private let cacheTTL: TimeInterval = 30 * 60 // 30 minutes to stay comfortably inside Apple WeatherKit free tier
    private var memoryCache: [String: WorldWeatherSnapshot] = [:]

    func fetchWeather(
        for worldID: DioramaWorldID,
        customCoordinate: CLLocationCoordinate2D? = nil,
        customCityName: String? = nil,
        customCountry: String? = nil,
        customTimeZone: TimeZone? = nil,
        forceRefresh: Bool = false
    ) async -> WorldWeatherSnapshot {
        let cacheKey = customCityName != nil ? "local-\(worldID.rawValue)" : worldID.rawValue
        if !forceRefresh,
           let cached = memoryCache[cacheKey],
           Date().timeIntervalSince(cached.updatedAt) < cacheTTL {
            return cached
        }

        let lat = customCoordinate?.latitude ?? worldID.latitude
        let lon = customCoordinate?.longitude ?? worldID.longitude
        let city = customCityName ?? worldID.englishName
        let country = customCountry ?? worldID.englishCountry
        let tz = customTimeZone ?? (TimeZone(identifier: worldID.timeZoneIdentifier) ?? .current)

        // 1. Primary: Native Apple WeatherKit
        if let appleSnap = await fetchViaAppleWeatherKit(
            worldID: worldID,
            latitude: lat,
            longitude: lon,
            city: city,
            country: country,
            timeZone: tz
        ) {
            memoryCache[cacheKey] = appleSnap
            return appleSnap
        }

        // 2. Graceful Fallback: Free Open-Meteo (zero-key, keeps simulator & offline edge cases working)
        if let meteoSnap = await fetchViaOpenMeteo(
            worldID: worldID,
            latitude: lat,
            longitude: lon,
            city: city,
            country: country,
            timeZone: tz
        ) {
            memoryCache[cacheKey] = meteoSnap
            return meteoSnap
        }

        // 3. Final Offline Fallback: Curated showcase preset
        var fallback = WorldCatalog.defaultSnapshot(for: worldID)
        fallback.cityName = city
        fallback.country = country
        return fallback
    }

    // MARK: - Apple WeatherKit

    private func fetchViaAppleWeatherKit(
        worldID: DioramaWorldID,
        latitude: Double,
        longitude: Double,
        city: String,
        country: String,
        timeZone: TimeZone
    ) async -> WorldWeatherSnapshot? {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        do {
            let service = WeatherService.shared
            let weather = try await service.weather(for: location)
            let attribution = try? await service.attribution

            let current = weather.currentWeather
            let tempC = Int(current.temperature.converted(to: .celsius).value.rounded())
            let windKmh = Int(current.wind.speed.converted(to: .kilometersPerHour).value.rounded())
            let windDeg = current.wind.direction.converted(to: .degrees).value
            let kind = Self.mapAppleCondition(current.condition, windKmh: windKmh)

            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = timeZone
            let nowComp = cal.dateComponents([.hour, .minute], from: current.date)
            let localHour = Double(nowComp.hour ?? 12) + Double(nowComp.minute ?? 0) / 60.0

            let hourlyPoints: [HourlyPoint] = weather.hourlyForecast.forecast.prefix(24).map { h in
                let hc = cal.dateComponents([.hour], from: h.date)
                let hw = Int(h.wind.speed.converted(to: .kilometersPerHour).value.rounded())
                return HourlyPoint(
                    hour: Double(hc.hour ?? 0),
                    temperatureC: Int(h.temperature.converted(to: .celsius).value.rounded()),
                    weather: Self.mapAppleCondition(h.condition, windKmh: hw),
                    windKmh: hw
                )
            }

            let shortFmt = DateFormatter()
            shortFmt.timeZone = timeZone
            shortFmt.locale = Locale(identifier: "en_US_POSIX")
            shortFmt.dateFormat = "EEEEE"

            let fullFmt = DateFormatter()
            fullFmt.timeZone = timeZone
            fullFmt.locale = Locale(identifier: "en_US_POSIX")
            fullFmt.dateFormat = "EEEE"

            let dailyPoints: [DailyPoint] = weather.dailyForecast.forecast.prefix(7).map { d in
                let dw = Int(d.wind.speed.converted(to: .kilometersPerHour).value.rounded())
                let snowCm = Int(max(0, d.snowfallAmount.converted(to: .centimeters).value).rounded())
                return DailyPoint(
                    weekdayShort: shortFmt.string(from: d.date),
                    weekdayFull: fullFmt.string(from: d.date),
                    highC: Int(d.highTemperature.converted(to: .celsius).value.rounded()),
                    lowC: Int(d.lowTemperature.converted(to: .celsius).value.rounded()),
                    weather: Self.mapAppleCondition(d.condition, windKmh: dw),
                    snowCm: snowCm,
                    sampleHour: 14.0
                )
            }

            let totalSnowCm = max(dailyPoints.first?.snowCm ?? 0, worldID == .zermatt && kind == .snow ? 24 : 0)
            let legalURL = attribution?.legalPageURL.absoluteString ?? "https://weatherkit.apple.com/legal-attribution.html"

            return WorldWeatherSnapshot(
                worldID: worldID,
                cityName: city,
                country: country,
                temperatureC: tempC,
                weather: kind,
                windKmh: windKmh,
                windDirectionDeg: windDeg,
                snowDepthCm: totalSnowCm,
                localHour: localHour,
                poeticCaption: WorldCatalog.poeticCaptionKey(for: worldID, weather: kind),
                hourly: hourlyPoints.isEmpty ? WorldCatalog.syntheticHourly(baseTemp: tempC, baseWeather: kind, baseWind: windKmh) : hourlyPoints,
                daily: dailyPoints.isEmpty ? WorldCatalog.defaultWeekly(baseTemp: tempC, weather: kind) : dailyPoints,
                source: .appleWeatherKit,
                attributionURLString: legalURL,
                updatedAt: Date()
            )
        } catch {
            return nil
        }
    }

    static func mapAppleCondition(_ condition: WeatherCondition, windKmh: Int) -> WeatherKind {
        if windKmh >= 48 { return .gale }
        switch condition {
        case .blizzard, .blowingSnow, .flurries, .heavySnow, .snow, .sleet, .freezingRain, .freezingDrizzle, .wintryMix, .hail:
            return .snow
        case .drizzle, .heavyRain, .isolatedThunderstorms, .rain, .scatteredThunderstorms, .strongStorms, .sunShowers, .thunderstorms:
            return .rain
        case .hurricane, .tropicalStorm, .windy:
            return .gale
        default:
            return .clear
        }
    }

    // MARK: - Open-Meteo Fallback

    private struct OpenMeteoResponse: Decodable {
        struct Current: Decodable {
            let time: String
            let temperature_2m: Double
            let weather_code: Int
            let wind_speed_10m: Double
            let wind_direction_10m: Double
        }
        let current: Current
    }

    static func mapWmoCode(_ code: Int, windKmh: Double) -> WeatherKind {
        if windKmh >= 45.0 { return .gale }
        if (71...77).contains(code) || code == 85 || code == 86 { return .snow }
        if (51...67).contains(code) || (80...82).contains(code) || code >= 95 { return .rain }
        return .clear
    }

    private func fetchViaOpenMeteo(
        worldID: DioramaWorldID,
        latitude: Double,
        longitude: Double,
        city: String,
        country: String,
        timeZone: TimeZone
    ) async -> WorldWeatherSnapshot? {
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,weather_code,wind_speed_10m,wind_direction_10m&timezone=auto"
        guard let url = URL(string: urlStr) else { return nil }
        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 8
            let (data, _) = try await URLSession.shared.data(for: req)
            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            let cur = decoded.current
            let tempC = Int(cur.temperature_2m.rounded())
            let windKmh = Int(cur.wind_speed_10m.rounded())
            let kind = Self.mapWmoCode(cur.weather_code, windKmh: cur.wind_speed_10m)

            var localHour = 12.0
            let parts = cur.time.split(separator: "T")
            if parts.count == 2 {
                let hm = parts[1].split(separator: ":")
                if hm.count >= 2, let hh = Double(hm[0]), let mm = Double(hm[1]) {
                    localHour = hh + mm / 60.0
                }
            }

            return WorldWeatherSnapshot(
                worldID: worldID,
                cityName: city,
                country: country,
                temperatureC: tempC,
                weather: kind,
                windKmh: windKmh,
                windDirectionDeg: cur.wind_direction_10m,
                snowDepthCm: kind == .snow ? 22 : 0,
                localHour: localHour,
                poeticCaption: WorldCatalog.poeticCaptionKey(for: worldID, weather: kind),
                hourly: WorldCatalog.syntheticHourly(baseTemp: tempC, baseWeather: kind, baseWind: windKmh),
                daily: WorldCatalog.defaultWeekly(baseTemp: tempC, weather: kind),
                source: .openMeteo,
                updatedAt: Date()
            )
        } catch {
            return nil
        }
    }
}
