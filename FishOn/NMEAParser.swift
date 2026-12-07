//
//  NMEAParser.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation

struct NMEAParser {
    // Verify the *..*HH checksum; drop corrupt lines.
    static func checksumOK(_ line: String) -> Bool {
        guard let star = line.firstIndex(of: "*") else { return false }
        let body = line[line.index(after: line.startIndex)..<star]
        var cs: UInt8 = 0
        for b in body.utf8 { cs ^= b }
        let hex = line[line.index(after: star)...].prefix(2)
        guard let want = UInt8(hex, radix: 16) else { return false }
        return cs == want
    }

    // Parse one sentence into `data`. Returns true if anything changed.
    @discardableResult
    static func apply(_ raw: String, to data: inout BoatData) -> Bool {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.hasPrefix("$"), checksumOK(line) else { return false }
        guard let star = line.firstIndex(of: "*") else { return false }
        let body = String(line[line.index(after: line.startIndex)..<star])
        let p = body.components(separatedBy: ",")
        guard let tag0 = p.first, tag0.count >= 5 else { return false }
        let type = String(tag0.dropFirst(2))   // strip "YD" talker id
        var changed = false

        switch type {
        case "HDG":
            if p.count > 1, let v = Double(p[1]) { data.heading = v; data.headingUpdated = Date(); changed = true }
        case "HDM":
            if p.count > 1, let v = Double(p[1]) { data.heading = v; data.headingUpdated = Date(); changed = true }
        case "RPM":
            // $YDRPM,E,0,625.0,,A
            if p.count > 3, p[1] == "E", let v = Double(p[3]) {
                if p[2] == "0" { data.rpmPort = v }
                else if p[2] == "1" { data.rpmStbd = v }
                data.rpm = max(data.rpmPort ?? 0, data.rpmStbd ?? 0)
                changed = true
            }
        case "DBT":
            // $YDDBT,8.4,f,2.59,M,1.41,F  → feet in p[1]
            if p.count > 1, let v = Double(p[1]) { data.depthFt = v; changed = true }
        case "DPT":
            if data.depthFt == nil, p.count > 1, let m = Double(p[1]) { data.depthFt = m * 3.28084; changed = true }
        case "MTW":
            // $YDMTW,33.1,C → °F
            if p.count > 1, let c = Double(p[1]) { data.waterTempF = c * 9/5 + 32; changed = true }
        case "XDR":
            // walk 4-field groups: type,value,unit,name
            var i = 1
            while i + 3 < p.count {
                let val = Double(p[i+1]); let name = p[i+3]
                if let val = val {
                    if name == "Engine#0" && p[i] == "C" { data.engTempF = val * 9/5 + 32; changed = true }
                    else if name == "Alternator#0" && p[i] == "U" { data.altVolts = val; changed = true }
                    else if name == "EngineHours#0" && p[i] == "G" { data.engHours = val; changed = true }
                }
                i += 4
            }
        default:
            break
        }
        if changed { data.updated = Date() }
        return changed
    }
}
