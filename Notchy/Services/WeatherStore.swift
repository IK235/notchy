import Combine
import CoreLocation
import Foundation

struct WeatherInfo: Equatable {
    var temperature: Double = 0
    var condition: String = "Okänt"
    var symbol: String = "cloud.fill"
    var locationName: String = "Hämtar…"
    var isDay: Bool = true

    var temperatureFormatted: String {
        String(format: "%.0f°", temperature)
    }
}

@MainActor
final class WeatherStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var weather = WeatherInfo()
    @Published private(set) var accessGranted = false
    @Published private(set) var statusMessage = "Hämtar väder…"

    private let locationManager = CLLocationManager()
    private var refreshTimer: Timer?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func startMonitoring() {
        requestLocationAccess()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 900, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.fetchWeatherIfPossible()
            }
        }
    }

    func stopMonitoring() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func requestLocationAccess() {
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            accessGranted = true
            locationManager.requestLocation()
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        default:
            accessGranted = false
            statusMessage = "Aktivera plats i Systeminställningar"
        }
    }

    func refresh() {
        if accessGranted {
            locationManager.requestLocation()
        } else {
            requestLocationAccess()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            await self.fetchWeather(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
            await self.reverseGeocode(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.statusMessage = "Kunde inte hämta plats"
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            switch self.locationManager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                self.accessGranted = true
                self.locationManager.requestLocation()
            case .denied, .restricted:
                self.accessGranted = false
                self.statusMessage = "Platsåtkomst nekad"
            default:
                break
            }
        }
    }

    private func fetchWeatherIfPossible() {
        guard accessGranted else { return }
        locationManager.requestLocation()
    }

    private func fetchWeather(latitude: Double, longitude: Double) async {
        let urlString = "https://api.open-meteo.com/v1/forecast?latitude=\(latitude)&longitude=\(longitude)&current=temperature_2m,weather_code,is_day&timezone=auto"
        guard let url = URL(string: urlString) else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let response = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            let code = response.current.weatherCode
            let mapped = Self.mapWeatherCode(code, isDay: response.current.isDay == 1)
            weather = WeatherInfo(
                temperature: response.current.temperature,
                condition: mapped.label,
                symbol: mapped.symbol,
                locationName: weather.locationName,
                isDay: response.current.isDay == 1
            )
            statusMessage = ""
        } catch {
            statusMessage = "Kunde inte hämta väder"
        }
    }

    private func reverseGeocode(_ location: CLLocation) async {
        let geocoder = CLGeocoder()
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            if let name = placemarks.first?.locality {
                weather.locationName = name
            }
        } catch {
            weather.locationName = "Din plats"
        }
    }

    private static func mapWeatherCode(_ code: Int, isDay: Bool) -> (label: String, symbol: String) {
        switch code {
        case 0: return ("Klart", isDay ? "sun.max.fill" : "moon.stars.fill")
        case 1, 2, 3: return ("Molnigt", isDay ? "cloud.sun.fill" : "cloud.moon.fill")
        case 45, 48: return ("Dimma", "cloud.fog.fill")
        case 51, 53, 55: return ("Duggregn", "cloud.drizzle.fill")
        case 61, 63, 65: return ("Regn", "cloud.rain.fill")
        case 71, 73, 75: return ("Snö", "cloud.snow.fill")
        case 80, 81, 82: return ("Skurar", "cloud.heavyrain.fill")
        case 95, 96, 99: return ("Åska", "cloud.bolt.rain.fill")
        default: return ("Okänt", "cloud.fill")
        }
    }
}

private struct OpenMeteoResponse: Decodable {
    let current: OpenMeteoCurrent
}

private struct OpenMeteoCurrent: Decodable {
    let temperature: Double
    let weatherCode: Int
    let isDay: Int

    enum CodingKeys: String, CodingKey {
        case temperature = "temperature_2m"
        case weatherCode = "weather_code"
        case isDay = "is_day"
    }
}
