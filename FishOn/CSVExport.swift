//
//  CSVExport.swift
//  FishOn
//
//  Created by Brian Coulter on 11/12/26.
//

import Foundation

enum CSVExport {
    static func make(from catches: [CatchRecord]) -> String {
        let headers = [
            "timestamp","type","rod","fight_secs","fishing_method","species",
            "length_in","weight_lb","size_method","tackle","has_photo",
            "lat","lon","moon","sun","tide","tide_source","tide_now_ft","tide_next_ft",
            "heading","sog_kts","cog_deg","stw","rpm","water_temp_f","depth_ft",
            "current_kts","current_set","current_dir",
            "eng_temp_f","alt_volts","eng_hours",
            "air_temp_f","cloud_pct","wind_mph"
        ]
        let iso = ISO8601DateFormatter()
        func q(_ s: String) -> String { "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\"" }
        func n(_ v: Double?) -> String { v.map { String($0) } ?? "" }
        func i(_ v: Int?) -> String { v.map { String($0) } ?? "" }

        var rows = [headers.map(q).joined(separator: ",")]
        for c in catches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let tackleStr = c.tackle?.map { "\($0.key)=\($0.value)" }.joined(separator: "|") ?? ""
            let fields = [
                iso.string(from: c.timestamp), c.type, c.rod ?? "", i(c.fightSecs),
                c.fishingMethod, c.species ?? "",
                n(c.lengthIn), n(c.weightLb), c.sizeMethod ?? "", tackleStr, c.photo == nil ? "no" : "yes",
                n(c.lat), n(c.lon), c.moon ?? "", c.sun ?? "", c.tide ?? "", c.tideSource ?? "",
                n(c.tideNowFt), n(c.tideNextFt),
                n(c.heading), n(c.sogKts), n(c.cogDeg), n(c.stw), n(c.rpm),
                n(c.waterTempF), n(c.depthFt),
                n(c.currentKts), n(c.currentSet), c.currentDir ?? "",
                n(c.engTempF), n(c.altVolts), n(c.engHours),
                n(c.airTempF), n(c.cloudPct), n(c.windMph)
            ]
            rows.append(fields.map(q).joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    // Write to a temp file and return its URL for the share sheet.
    static func writeTempFile(_ csv: String) -> URL? {
        let name = "fish_on_\(Date().formatted(.iso8601.year().month().day())).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try csv.write(to: url, atomically: true, encoding: .utf8); return url }
        catch { return nil }
    }
}
