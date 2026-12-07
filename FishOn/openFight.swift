//
//  openFight.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import Combine

// A fish currently being fought — struck, not yet resolved.
struct OpenFight: Identifiable {
    let id = UUID()
    let rod: String
    let strikeTs: Date
    // Environment snapshot captured at the strike moment:
    var snapshot: EnvSnapshot
}

// Everything captured at the instant of a strike.
struct EnvSnapshot {
    var ts: Date
    var lat: Double?, lon: Double?
    var moon: String?, sun: String?
    var tide: String?, tideSource: String?, tideNowFt: Double?, tideNextFt: Double?
    var heading: Double?, rpm: Double?, stw: Double?, depthFt: Double?, waterTempF: Double?
    var engTempF: Double?, altVolts: Double?, engHours: Double?
    var currentKts: Double?, currentSet: Double?, currentDir: String?
    var airTempF: Double?, cloudPct: Double?, windMph: Double?
    var sogKts: Double?, cogDeg: Double?
}

final class FightStore: ObservableObject {
    @Published var fights: [String: OpenFight] = [:]  // keyed by rod

    func strike(rod: String, snapshot: EnvSnapshot) {
        fights[rod] = OpenFight(rod: rod, strikeTs: snapshot.ts, snapshot: snapshot)
    }
    func fight(for rod: String) -> OpenFight? { fights[rod] }
    func clear(rod: String) { fights.removeValue(forKey: rod) }
    var count: Int { fights.count }
}
