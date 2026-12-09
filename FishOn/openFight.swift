//
//  openFight.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import Combine
import SwiftData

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


// Owns the open "trip" and rolls it over. A trip auto-starts on the first
// event, auto-closes at day rollover or 6h idle, and can be ended manually.
final class TripManager: ObservableObject {
    @Published var currentTripID: UUID? = nil
    private let idleCutoff: TimeInterval = 6 * 3600

    @discardableResult
    func ensureOpenTrip(_ ctx: ModelContext) -> UUID {
        let now = Date()
        var open = fetchOpen(ctx)
        if let t = open {
            let stale = now.timeIntervalSince(t.lastActivity) > idleCutoff
                || !Calendar.current.isDate(now, inSameDayAs: t.lastActivity)
            if stale { t.endTs = t.lastActivity; open = nil }
        }
        let trip: Trip
        if let t = open {
            trip = t
        } else {
            let t = Trip(name: Self.defaultName(now))
            ctx.insert(t)
            trip = t
        }
        trip.lastActivity = now
        try? ctx.save()
        currentTripID = trip.id
        return trip.id
    }

    func endCurrentTrip(_ ctx: ModelContext) {
        if let t = fetchOpen(ctx) { t.endTs = Date(); try? ctx.save() }
        currentTripID = nil
    }

    func startNewTrip(_ ctx: ModelContext, name: String? = nil) {
        if let t = fetchOpen(ctx) { t.endTs = Date() }
        let t = Trip(name: name ?? Self.defaultName(Date()))
        ctx.insert(t)
        try? ctx.save()
        currentTripID = t.id
    }

    func refreshCurrent(_ ctx: ModelContext) {
        currentTripID = fetchOpen(ctx)?.id
    }

    private func fetchOpen(_ ctx: ModelContext) -> Trip? {
        let d = FetchDescriptor<Trip>(
            predicate: #Predicate { $0.endTs == nil },
            sortBy: [SortDescriptor(\.startTs, order: .reverse)])
        return (try? ctx.fetch(d))?.first
    }

    static func defaultName(_ d: Date) -> String {
        "Trip — " + d.formatted(.dateTime.month(.abbreviated).day())
    }
}
