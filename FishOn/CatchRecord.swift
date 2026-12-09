//
//  CatchRecord.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import SwiftData



@Model
final class CatchRecord {
    var id: UUID
    var tripID: UUID?
    var timestamp: Date
    var type: String          // "caught" | "release" | "lost"
    var rod: String?          // rigger_port, planer_stbd, shotgun, etc.
    var strikeTs: Date?
    var fightSecs: Int?
    var species: String?
    var lengthIn: Double?
    var weightLb: Double?
    var sizeMethod: String?   // "slider" | "vision"
    var fishingMethod: String // "troll" | "spear" | "bottom" | "jig" | "fly"

    // Tackle (flattened for simplicity)
    var tackle: [String: String]?

    // Environment snapshot
    var lat: Double?
    var lon: Double?
    var moon: String?
    var sun: String?
    var tide: String?
    var tideSource: String?
    var tideNowFt: Double?
    var tideNextFt: Double?

    // Boat (NMEA) snapshot
    var heading: Double?
    var rpm: Double?
    var stw: Double?
    var depthFt: Double?
    var waterTempF: Double?
    var engTempF: Double?
    var altVolts: Double?
    var engHours: Double?

    // Current
    var currentKts: Double?
    var currentSet: Double?
    var currentDir: String?

    // Weather
    var airTempF: Double?
    var cloudPct: Double?
    var windMph: Double?

    // SOG/COG at capture
    var sogKts: Double?
    var cogDeg: Double?
    
    @Attribute(.externalStorage) var photo: Data?

    init(type: String, rod: String? = nil, strikeTs: Date? = nil) {
        self.id = UUID()
        self.timestamp = Date()
        self.type = type
        self.rod = rod
        self.strikeTs = strikeTs
        self.fishingMethod = "troll"
    }
}



@Model
final class Trip {
    var id: UUID
    var name: String
    var startTs: Date
    var endTs: Date?           // nil = open
    var lastActivity: Date
    var notes: String?

    init(name: String, startTs: Date = Date()) {
        self.id = UUID()
        self.name = name
        self.startTs = startTs
        self.lastActivity = startTs
    }
}

@Model
final class RitualEvent {
    var id: UUID
    var timestamp: Date
    var kind: String           // "beer" | "tribute"
    var lat: Double?
    var lon: Double?
    var tripID: UUID?

    init(kind: String, lat: Double? = nil, lon: Double? = nil, tripID: UUID? = nil) {
        self.id = UUID()
        self.timestamp = Date()
        self.kind = kind
        self.lat = lat
        self.lon = lon
        self.tripID = tripID
    }
}
