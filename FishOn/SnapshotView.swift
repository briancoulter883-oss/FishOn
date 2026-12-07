//
//  SnapshotView.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation

// Assembles an EnvSnapshot from the live models at the moment of a strike.
enum SnapshotBuilder {
    static func make(boat: BoatModel, loc: LocationManager,
                     tide: TideService, weather: WeatherService,
                     current: CurrentModel) -> EnvSnapshot {
        let now = Date()
        let la = loc.lat, lo = loc.lon
        let ms = now.timeIntervalSince1970*1000

        // Sun / moon
        let moon = EnvCalc.moonPhase(now)
        let sun = (la != nil && lo != nil) ? EnvCalc.sunText(now, lat: la!, lon: lo!) : nil

        // Tide (structured + display)
        var tideStr: String? = nil, tideSrc: String? = nil
        var nowFt: Double? = nil, nextFt: Double? = nil
        if let la, let lo {
            tideStr = tide.display(at: ms, lat: la, lon: lo)
            tideSrc = tide.source
            if let st = tide.state(at: ms) { nowFt = st.nowFt; nextFt = st.nextFt }
        }

        // Current
        var cKts: Double? = nil, cSet: Double? = nil, cDir: String? = nil
        if let c = current.current(rpm: boat.data.rpm, headingDeg: boat.data.heading,
                                   sogKts: loc.sogKts, cogDeg: loc.cogDeg) {
            cKts = c.speedKts; cSet = c.setDeg; cDir = c.dir
        }
        let stw = boat.data.rpm.map { current.rpmToStw($0) }

        return EnvSnapshot(
            ts: now, lat: la, lon: lo, moon: moon, sun: sun,
            tide: tideStr, tideSource: tideSrc, tideNowFt: nowFt, tideNextFt: nextFt,
            heading: boat.data.heading, rpm: boat.data.rpm, stw: stw,
            depthFt: boat.data.depthFt, waterTempF: boat.data.waterTempF,
            engTempF: boat.data.engTempF, altVolts: boat.data.altVolts, engHours: boat.data.engHours,
            currentKts: cKts, currentSet: cSet, currentDir: cDir,
            airTempF: weather.weather.tempF, cloudPct: weather.weather.cloudPct, windMph: weather.weather.windMph,
            sogKts: loc.sogKts, cogDeg: loc.cogDeg
        )
    }
}
