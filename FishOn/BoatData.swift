//
//  BoatData.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation

// Live instrument state parsed from the YDWG NMEA stream.
struct BoatData {
    var heading: Double? = nil
    var headingUpdated: Date? = nil
    var rpm: Double? = nil          // max of engines
    var rpmPort: Double? = nil
    var rpmStbd: Double? = nil
    var depthFt: Double? = nil      // feet
    var waterTempF: Double? = nil   // °F
    var engTempF: Double? = nil
    var altVolts: Double? = nil
    var engHours: Double? = nil
    var updated: Date = Date()
}
