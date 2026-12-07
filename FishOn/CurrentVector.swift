//
//  CurrentVector.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import Combine

struct CalPoint: Codable, Identifiable {
    var id = UUID()
    let rpm: Double
    let sog: Double   // knots, = STW at zero current
}

struct CurrentResult {
    let speedKts: Double
    let setDeg: Double     // direction current flows toward
    let dir: String        // compass name
    let valid: Bool
}

final class CurrentModel: ObservableObject {
    @Published var points: [CalPoint] = []
    @Published var hatchWidthIn: Double = UserDefaults.standard.double(forKey: "hatchWidth") == 0 ? 28 : UserDefaults.standard.double(forKey: "hatchWidth") {
        didSet { UserDefaults.standard.set(hatchWidthIn, forKey: "hatchWidth") }
    }

    static let gateKts = 2.61   // 3 mph

    init() { load() }

    // RPM → speed through water, from calibration curve (linear interp).
    func rpmToStw(_ rpm: Double) -> Double {
        guard points.count >= 2 else { return rpm/330.0 } // rough fallback
        let s = points.sorted { $0.rpm < $1.rpm }
        if rpm <= s.first!.rpm { return s.first!.sog }
        if rpm >= s.last!.rpm { return s.last!.sog }
        for i in 0..<(s.count-1) {
            if rpm >= s[i].rpm && rpm <= s[i+1].rpm {
                let t = (rpm - s[i].rpm)/(s[i+1].rpm - s[i].rpm)
                return s[i].sog + t*(s[i+1].sog - s[i].sog)
            }
        }
        return rpm/330.0
    }

    // Current = GPS vector − water vector. nil when below gate (not trolling).
    func current(rpm: Double?, headingDeg: Double?,
                 sogKts: Double?, cogDeg: Double?) -> CurrentResult? {
        guard let rpm, let hdg = headingDeg, let sog = sogKts, let cog = cogDeg,
              sog >= Self.gateKts else { return nil }
        let rad = Double.pi/180
        let stw = rpmToStw(rpm)
        let dN = sog*cos(cog*rad) - stw*cos(hdg*rad)
        let dE = sog*sin(cog*rad) - stw*sin(hdg*rad)
        let speed = (dN*dN + dE*dE).squareRoot()
        var set = atan2(dE, dN)*180/Double.pi
        set = (set + 360).truncatingRemainder(dividingBy: 360)
        return CurrentResult(speedKts: speed, setDeg: set,
                             dir: EnvCalc.bearingName(set), valid: true)
    }

    // Capture a calibration point: current RPM + current SOG (in slack water).
    func mark(rpm: Double, sog: Double) {
        points.append(CalPoint(rpm: rpm, sog: sog))
        save()
    }
    func removePoint(_ id: UUID) {
        points.removeAll { $0.id == id }
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(points) {
            UserDefaults.standard.set(d, forKey: "calPoints")
        }
    }
    private func load() {
        if let d = UserDefaults.standard.data(forKey: "calPoints"),
           let p = try? JSONDecoder().decode([CalPoint].self, from: d) {
            points = p
        }
    }
}

