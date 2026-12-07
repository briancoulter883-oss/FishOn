//
//  Environment.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation

enum EnvCalc {

    // ── Moon phase ──────────────────────────────────────────────
    static func moonPhase(_ d: Date = Date()) -> String {
        let known = 947116800.0 // 2000-01-06 UTC as Unix seconds
        let days = (d.timeIntervalSince1970 - known) / 86400.0
        let cycle = 29.53058867
        let phase = ((days.truncatingRemainder(dividingBy: cycle)) + cycle)
                        .truncatingRemainder(dividingBy: cycle)
        let names: [(Double, String)] = [
            (0,"New moon"),(3.7,"Waxing crescent"),(7.4,"First quarter"),
            (11.1,"Waxing gibbous"),(14.8,"Full moon"),(18.5,"Waning gibbous"),
            (22.1,"Last quarter"),(25.8,"Waning crescent")
        ]
        for i in stride(from: names.count-1, through: 0, by: -1) {
            if phase >= names[i].0 { return names[i].1 }
        }
        return "New moon"
    }

    // ── Sun altitude + azimuth ──────────────────────────────────
    static func sunAltAz(_ d: Date, lat: Double, lon: Double) -> (alt: Double, az: Double) {
        let rad = Double.pi/180, deg = 180/Double.pi
        let jd = d.timeIntervalSince1970/86400.0 + 2440587.5
        let n = jd - 2451545.0
        let L = (280.460 + 0.9856474*n).truncatingRemainder(dividingBy: 360)
        let g = ((357.528 + 0.9856003*n).truncatingRemainder(dividingBy: 360)) * rad
        let lambda = (L + 1.915*sin(g) + 0.020*sin(2*g)) * rad
        let eps = 23.439 * rad
        let decl = asin(sin(eps)*sin(lambda))
        let ra = atan2(cos(eps)*sin(lambda), cos(lambda))
        let gmst = (280.46061837 + 360.98564736629*n).truncatingRemainder(dividingBy: 360)
        let lst = (gmst + lon).truncatingRemainder(dividingBy: 360)
        let ha = (lst - ra*deg) * rad
        let latR = lat*rad
        let alt = asin(sin(latR)*sin(decl) + cos(latR)*cos(decl)*cos(ha))
        var az = atan2(sin(ha), cos(ha)*sin(latR) - tan(decl)*cos(latR))
        az = ((az*deg + 180).truncatingRemainder(dividingBy: 360) + 360)
                .truncatingRemainder(dividingBy: 360)
        return (alt*deg, az)
    }

    static func sunText(_ d: Date, lat: Double, lon: Double) -> String {
        let (alt, az) = sunAltAz(d, lat: lat, lon: lon)
        let a = Int(alt.rounded())
        let dir = bearingName(az)
        if a < -6 { return "Night" }
        if a < 0  { return "Twilight · \(dir)" }
        if a < 15 { return "Low \(a)° · \(dir)" }
        if a < 45 { return "Mid \(a)° · \(dir)" }
        return "High \(a)° · \(dir)"
    }

    // ── Compass naming ──────────────────────────────────────────
    static func bearingName(_ deg: Double) -> String {
        let dirs = ["N","NNE","NE","ENE","E","ESE","SE","SSE",
                    "S","SSW","SW","WSW","W","WNW","NW","NNW"]
        let d = ((deg.truncatingRemainder(dividingBy: 360)) + 360)
                    .truncatingRemainder(dividingBy: 360)
        return dirs[Int((d/22.5).rounded()) % 16]
    }

    static func arrow(_ deg: Double) -> String {
        let a = ["↑","↗","→","↘","↓","↙","←","↖"]
        let d = ((deg.truncatingRemainder(dividingBy: 360)) + 360)
                    .truncatingRemainder(dividingBy: 360)
        return a[Int((d/45).rounded()) % 8]
    }
}
