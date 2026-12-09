//
//  LogView.swift
//  FishOn
//

import SwiftUI
import SwiftData

struct LogView: View {
    let tripID: UUID?
    @Query(sort: \CatchRecord.timestamp, order: .reverse) private var allCatches: [CatchRecord]

    private var shown: [CatchRecord] {
        guard let tid = tripID else { return [] }
        return allCatches.filter { $0.tripID == tid }
    }

    var body: some View {
        if shown.isEmpty {
            Text(tripID == nil
                 ? "No trip open — a strike or a beer starts one"
                 : "No catches yet — tap a rod on the strike")
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
        } else {
            VStack(spacing: 8) {
                ForEach(shown) { c in
                    CatchRow(c: c)
                }
            }
        }
    }
}

struct CatchRow: View {
    let c: CatchRecord

    private var typeLabel: String {
        switch c.type {
        case "caught": return "Landed"
        case "release": return "Released"
        case "lost": return "Lost"
        default: return c.type
        }
    }
    private var typeColor: Color {
        switch c.type {
        case "caught": return .blue
        case "release": return .green
        case "lost": return .orange
        default: return .gray
        }
    }
    private var rodLabel: String? { c.rod.flatMap { Tackle.positionForRod($0) } }
    private var sizeStr: String? {
        if let l = c.lengthIn, let w = c.weightLb { return "\(Int(l))\" · \(String(format: "%.1f", w)) lb" }
        if let l = c.lengthIn { return "\(Int(l))\"" }
        return nil
    }
    private var fightStr: String? {
        guard let s = c.fightSecs else { return nil }
        return s >= 60 ? "\(s/60)m \(s%60)s fight" : "\(s)s fight"
    }
    private var condStr: String {
        var parts: [String] = []
        if let m = c.moon { parts.append(m) }
        if let t = c.tide { parts.append(t) }
        return parts.joined(separator: " · ")
    }
    private var currentStr: String? {
        guard let k = c.currentKts, let d = c.currentDir else { return nil }
        return String(format: "%.1f mph %@", k.ktsToMph, d)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(c.species ?? (c.type == "lost" ? "Lost fish" : "Unknown"))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(typeLabel)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(typeColor.opacity(0.15), in: Capsule())
                    .foregroundStyle(typeColor)
                Text(c.timestamp.formatted(date: .omitted, time: .shortened))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let r = rodLabel {
                Text([r, fightStr].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.orange)
            }
            if let s = sizeStr {
                Text(s).font(.caption).foregroundStyle(.green)
            }
            if let photo = c.photo, let ui = UIImage(data: photo) {
                Image(uiImage: ui).resizable().scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: 100).clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            if !condStr.isEmpty {
                Text(condStr).font(.caption).foregroundStyle(.secondary)
            }
            if let cur = currentStr {
                Text(cur).font(.caption).foregroundStyle(.blue)
            }
        }
        .padding(10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
