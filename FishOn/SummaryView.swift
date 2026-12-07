//
//  SummaryView.swift
//  FishOn
//
//  Created by Brian Coulter on 11/12/26.
//

import SwiftUI
import SwiftData

struct SummaryView: View {
    @Query(sort: \CatchRecord.timestamp, order: .reverse) private var all: [CatchRecord]

    // Group into sessions by calendar day
    private var sessions: [(day: Date, catches: [CatchRecord])] {
        let groups = Dictionary(grouping: all) { Calendar.current.startOfDay(for: $0.timestamp) }
        return groups.map { (day: $0.key, catches: $0.value) }
            .sorted { $0.day > $1.day }
    }

    @State private var selected: Date? = nil

    private var current: [CatchRecord] {
        let day = selected ?? sessions.first?.day
        return sessions.first { $0.day == day }?.catches ?? []
    }

    var body: some View {
        NavigationStack {
            if sessions.isEmpty {
                ContentUnavailableView("No sessions yet", systemImage: "fish",
                    description: Text("Log catches to see summaries."))
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        sessionPicker
                        statRow
                        if let big = biggest { biggestCard(big) }
                        speciesCard
                        tideCard
                        currentCard
                        conditionsCard
                    }
                    .padding(.horizontal)
                }
                .navigationTitle("Summary")
            }
        }
    }

    private var sessionPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(sessions, id: \.day) { s in
                    let isSel = (selected ?? sessions.first?.day) == s.day
                    Button {
                        selected = s.day
                    } label: {
                        Text(s.day.formatted(.dateTime.month(.abbreviated).day()))
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(isSel ? Color.blue.opacity(0.15) : Color(.secondarySystemBackground),
                                        in: Capsule())
                            .foregroundStyle(isSel ? Color.blue : .primary)
                    }
                }
            }.padding(.vertical, 4)
        }
    }

    // MARK: stats

    private var landed: [CatchRecord] { current.filter { $0.type == "caught" } }
    private var released: [CatchRecord] { current.filter { $0.type == "release" } }
    private var lost: [CatchRecord] { current.filter { $0.type == "lost" } }
    private var landedCount: Int { landed.count + released.count }
    private var hookups: Int { landedCount + lost.count }
    private var landRate: Int? { hookups > 0 ? Int(Double(landedCount)/Double(hookups)*100) : nil }

    private var statRow: some View {
        HStack(spacing: 8) {
            stat("Landed", "\(landedCount)", "\(released.count) rel · \(lost.count) lost")
            stat("Landing rate", landRate.map { "\($0)%" } ?? "—", "\(hookups) hookups")
        }
    }

    private func stat(_ label: String, _ value: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased()).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
            Text(value).font(.system(.title2, design: .rounded).weight(.semibold))
            Text(sub).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private var biggest: CatchRecord? {
        current.filter { $0.lengthIn != nil }.max { ($0.lengthIn ?? 0) < ($1.lengthIn ?? 0) }
    }
    private func biggestCard(_ b: CatchRecord) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("BIGGEST FISH").font(.system(size: 9, weight: .semibold)).foregroundStyle(.green)
                Text(b.species ?? "—").font(.subheadline.weight(.semibold))
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text("\(Int(b.lengthIn ?? 0))\"").font(.title3.weight(.semibold))
                if let w = b.weightLb { Text(String(format: "%.1f lb", w)).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .padding(12)
        .background(Color.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: breakdown cards

    private var speciesCard: some View {
        let counts = Dictionary(grouping: landed.compactMap { $0.species }) { $0 }
            .mapValues { $0.count }.sorted { $0.value > $1.value }
        return barCard("Species landed", counts, .blue)
    }

    private var tideCard: some View {
        // Count all events by tide arrow/state (first token of the tide string)
        let counts = Dictionary(grouping: current.compactMap { tideKey($0.tide) }) { $0 }
            .mapValues { $0.count }.sorted { $0.value > $1.value }
        return counts.isEmpty ? AnyView(EmptyView())
                              : AnyView(barCard("Events by tide", counts, .teal))
    }

    private func tideKey(_ s: String?) -> String? {
        guard let s else { return nil }
        // "↑ · 1.8ft · 3.8ft" → "Rising"; "HI · ..." → "High"; lunar "Rising (est)" → "Rising"
        if s.hasPrefix("↑") { return "Rising" }
        if s.hasPrefix("↓") { return "Falling" }
        if s.hasPrefix("HI") { return "High" }
        if s.hasPrefix("LO") { return "Low" }
        return s.components(separatedBy: " ").first
    }

    private var currentCard: some View {
        let withCur = current.filter { $0.currentDir != nil }
        let byTide = Dictionary(grouping: withCur) { tideKey($0.tide) ?? "?" }
        let rows = byTide.map { (tide: $0.key,
                                 avg: $0.value.compactMap { $0.currentKts }.reduce(0,+) / Double(max(1,$0.value.count)),
                                 dir: dominantDir($0.value)) }
            .sorted { $0.tide < $1.tide }
        return rows.isEmpty ? AnyView(EmptyView()) : AnyView(
            VStack(alignment: .leading, spacing: 8) {
                Text("Current by tide").font(.subheadline.weight(.semibold))
                ForEach(rows, id: \.tide) { r in
                    HStack {
                        Text(r.tide).foregroundStyle(.secondary)
                        Spacer()
                        Text(r.dir).font(.caption).padding(.horizontal,6).padding(.vertical,2)
                            .background(Color.green.opacity(0.15), in: Capsule()).foregroundStyle(.green)
                        Text(String(format: "%.2f kts", r.avg)).font(.subheadline.weight(.medium)).foregroundStyle(.blue)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        )
    }

    private func dominantDir(_ recs: [CatchRecord]) -> String {
        let dirs = recs.compactMap { $0.currentDir }
        let counts = Dictionary(grouping: dirs) { $0 }.mapValues { $0.count }
        return counts.max { $0.value < $1.value }?.key ?? "—"
    }

    private var conditionsCard: some View {
        let temps = current.compactMap { $0.waterTempF }
        let winds = current.compactMap { $0.windMph }
        let airs = current.compactMap { $0.airTempF }
        func avg(_ a: [Double]) -> Double? { a.isEmpty ? nil : a.reduce(0,+)/Double(a.count) }
        return VStack(alignment: .leading, spacing: 6) {
            Text("Conditions").font(.subheadline.weight(.semibold))
            if let t = avg(airs) { condRow("Avg air temp", String(format: "%.1f°F", t)) }
            if let t = avg(temps) { condRow("Avg water temp", String(format: "%.1f°F", t)) }
            if let w = avg(winds) { condRow("Avg wind", String(format: "%.1f mph", w)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
    private func condRow(_ l: String, _ v: String) -> some View {
        HStack { Text(l).foregroundStyle(.secondary); Spacer(); Text(v).fontWeight(.medium) }
            .font(.subheadline)
    }

    // Generic horizontal bar card
    private func barCard(_ title: String, _ counts: [(key: String, value: Int)], _ color: Color) -> some View {
        let maxV = counts.map { $0.value }.max() ?? 1
        return VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold))
            ForEach(counts, id: \.key) { item in
                HStack(spacing: 8) {
                    Text(item.key).font(.caption).frame(width: 110, alignment: .leading).lineLimit(1)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(color)
                            .frame(width: g.size.width * CGFloat(item.value)/CGFloat(maxV))
                    }.frame(height: 6)
                    Text("\(item.value)").font(.caption).foregroundStyle(.secondary).frame(width: 20, alignment: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
