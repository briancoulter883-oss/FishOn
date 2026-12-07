//
//  WeatherService.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import Combine

struct WeatherData {
    var tempF: Double? = nil
    var cloudPct: Double? = nil
    var windMph: Double? = nil
    var desc: String = "—"
}

final class WeatherService: ObservableObject {
    @Published var weather = WeatherData()
    @Published var available = false

    func refresh(lat: Double, lon: Double) async {
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
            + "&current=temperature_2m,cloud_cover,wind_speed_10m"
            + "&temperature_unit=fahrenheit&wind_speed_unit=mph&timezone=auto"
        guard let url = URL(string: urlStr) else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard let c = json?["current"] as? [String: Any] else { return }
            let temp = c["temperature_2m"] as? Double
            let cloud = c["cloud_cover"] as? Double
            let wind = c["wind_speed_10m"] as? Double
            let desc: String
            switch cloud ?? 0 {
            case ..<20: desc = "Clear"
            case ..<50: desc = "Partly cloudy"
            case ..<80: desc = "Mostly cloudy"
            default: desc = "Overcast"
            }
            await MainActor.run {
                self.weather = WeatherData(tempF: temp, cloudPct: cloud, windMph: wind, desc: desc)
                self.available = true
            }
        } catch {
            await MainActor.run { self.available = false }
        }
    }
}
