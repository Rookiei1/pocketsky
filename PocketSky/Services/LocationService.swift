import CoreLocation
import Foundation

final class LocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var continuation: CheckedContinuation<ResolvedPlace?, Never>?

    struct ResolvedPlace {
        let coordinate: CLLocationCoordinate2D
        let cityName: String
        let country: String
        let timeZone: TimeZone
    }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func requestCurrentPlace() async -> ResolvedPlace? {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            return nil
        }
        return await withCheckedContinuation { cont in
            self.continuation = cont
            if status == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
        }
    }

    func searchCity(query: String) async -> ResolvedPlace? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        do {
            let placemarks = try await geocoder.geocodeAddressString(trimmed)
            guard let pm = placemarks.first, let loc = pm.location else { return nil }
            let city = pm.locality ?? pm.administrativeArea ?? pm.name ?? trimmed
            let country = pm.country ?? L10n.string("Global")
            let tz = pm.timeZone ?? .current
            return ResolvedPlace(coordinate: loc.coordinate, cityName: city, country: country, timeZone: tz)
        } catch {
            return nil
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            if continuation != nil {
                manager.requestLocation()
            }
        } else if status == .denied || status == .restricted {
            continuation?.resume(returning: nil)
            continuation = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.first else {
            continuation?.resume(returning: nil)
            continuation = nil
            return
        }
        let pending = continuation
        continuation = nil
        geocoder.reverseGeocodeLocation(loc) { placemarks, _ in
            let pm = placemarks?.first
            let city = pm?.locality ?? pm?.administrativeArea ?? L10n.string("My City")
            let country = pm?.country ?? L10n.string("Local")
            let tz = pm?.timeZone ?? .current
            pending?.resume(returning: ResolvedPlace(coordinate: loc.coordinate, cityName: city, country: country, timeZone: tz))
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        continuation?.resume(returning: nil)
        continuation = nil
    }
}
