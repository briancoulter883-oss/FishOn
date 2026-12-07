//
//  TideService.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import Combine

struct TideExtreme: Codable {
    let t: Double   // Unix ms
    let v: Double   // feet
    let type: String // "H" or "L"
}

struct TideState {
    let arrow: String   // ↑ ↓ HI LO
    let nowFt: Double
    let nextFt: Double
    let rising: Bool
}

final class TideService: ObservableObject {
    static let station = "TEC4621"   // Pelican Harbor, Bahamas
    @Published var source = "lunar"  // "noaa" or "lunar"

    private var hilo: [TideExtreme] = []
    private var fetched: Date? = nil

    init() { loadCache() }

    // Fetch today + 2 days of hi/lo, cache for offline use.
    func refresh() async {
        let fmt = DateFormatter(); fmt.dateFormat = "yyyyMMdd"
        let begin = fmt.string(from: Date())
        let end = fmt.string(from: Date().addingTimeInterval(2*86400))
        let urlStr = "https://api.tidesandcurrents.noaa.gov/api/prod/datagetter?product=predictions"
            + "&application=FishOn&datum=MLLW&station=\(Self.station)&time_zone=lst_ldt"
            + "&units=english&interval=hilo&format=json&begin_date=\(begin)&end_date=\(end)"
        guard let url = URL(string: urlStr) else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            guard let preds = json?["predictions"] as? [[String: String]] else { return }
            let inFmt = DateFormatter()
            inFmt.dateFormat = "yyyy-MM-dd HH:mm"
            inFmt.timeZone = TimeZone.current
            var parsed: [TideExtreme] = []
            for p in preds {
                guard let ts = p["t"], let vs = p["v"], let type = p["type"],
                      let date = inFmt.date(from: ts), let v = Double(vs) else { continue }
                parsed.append(TideExtreme(t: date.timeIntervalSince1970*1000, v: v, type: type))
            }
            if !parsed.isEmpty {
                hilo = parsed.sorted { $0.t < $1.t }
                fetched = Date()
                saveCache()
                await MainActor.run { self.source = "noaa" }
            }
        } catch {
            // keep cache / lunar fallback
        }
    }

    var needsRefresh: Bool {
        guard let f = fetched else { return true }
        if Date().timeIntervalSince(f) > 12*3600 { return true }
        if let last = hilo.last, Date().timeIntervalSince1970*1000 > last.t { return true }
        return false
    }

    // Current tide from cached NOAA extremes; nil → caller uses lunar.
    func state(at ms: Double) -> TideState? {
        guard hilo.count >= 2 else { return nil }
        var prev: TideExtreme? = nil, next: TideExtreme? = nil
        for i in 0..<(hilo.count-1) {
            if ms >= hilo[i].t && ms <= hilo[i+1].t { prev = hilo[i]; next = hilo[i+1]; break }
        }
        guard let p = prev, let n = next else { return nil }
        let frac = (ms - p.t)/(n.t - p.t)
        let nowFt = p.v + (n.v - p.v)*(1 - cos(frac*Double.pi))/2
        let rising = n.type == "H"
        let minsToNext = (n.t - ms)/60000, minsFromPrev = (ms - p.t)/60000
        let arrow: String
        if minsToNext <= 30 { arrow = n.type == "H" ? "HI" : "LO" }
        else if minsFromPrev <= 30 { arrow = p.type == "H" ? "HI" : "LO" }
        else { arrow = rising ? "↑" : "↓" }
        return TideState(arrow: arrow, nowFt: (nowFt*10).rounded()/10,
                         nextFt: (n.v*10).rounded()/10, rising: rising)
    }

    // Display string: NOAA if available, else lunar estimate.
    func display(at ms: Double, lat: Double, lon: Double) -> String {
        if let s = state(at: ms) {
            return "\(s.arrow) · \(fmt(s.nowFt))ft · \(fmt(s.nextFt))ft"
        }
        return lunarEstimate(Date(timeIntervalSince1970: ms/1000), lon: lon)
    }

    private func fmt(_ v: Double) -> String { String(format: "%.1f", v) }

    // Lunar semidiurnal fallback.
    private func lunarEstimate(_ d: Date, lon: Double) -> String {
        let rad = Double.pi/180
        let jd = d.timeIntervalSince1970/86400.0 + 2440587.5
        let n = jd - 2451545.0
        let moonLon = (218.316 + 13.176396*n).truncatingRemainder(dividingBy: 360)
        let gmst = (280.46061837 + 360.98564736629*n).truncatingRemainder(dividingBy: 360)
        let lst = ((gmst+lon).truncatingRemainder(dividingBy: 360)+360).truncatingRemainder(dividingBy: 360)
        let mha = ((lst - moonLon).truncatingRemainder(dividingBy: 360)+360).truncatingRemainder(dividingBy: 360)
        let phase = (mha*2)*rad
        let h = cos(phase), slope = -sin(phase)
        if h > 0.5 { return "High (est)" }
        if h < -0.5 { return "Low (est)" }
        return (slope > 0 ? "Rising" : "Falling") + " (est)"
    }

    // ── Cache ──
    private func saveCache() {
        let enc = try? JSONEncoder().encode(hilo)
        UserDefaults.standard.set(enc, forKey: "tideCache")
        UserDefaults.standard.set(fetched, forKey: "tideFetched")
    }
    private func loadCache() {
        if let d = UserDefaults.standard.data(forKey: "tideCache"),
           let arr = try? JSONDecoder().decode([TideExtreme].self, from: d) {
            hilo = arr
            if !arr.isEmpty { source = "noaa" }
        }
        fetched = UserDefaults.standard.object(forKey: "tideFetched") as? Date
    }
}
