//
//  SummaryView.swift
//  FishOn
//

import SwiftUI
import SwiftData

struct SummaryView: View {
    @Query(sort: \Trip.startTs, order: .reverse) private var trips: [Trip]
    @Query(sort: \CatchRecord.timestamp, order: .reverse) private var allCatches: [CatchRecord]
    @Query(sort: \RitualEvent.timestamp, order: .reverse) private var allRituals: [RitualEvent]

    // Legacy catches logged before trips existed, grouped by day.
    private var legacyDays: [(day: Date, catches: [CatchRecord])] {
        let orphans = allCatches.filter { $0.tripID == nil }
        let groups = Dictionary(grouping: orphans) { Calendar.current.startOfDay(for: $0.timestamp) }
        return groups.map { (day: $0.key, catches: $0.value) }.sorted { $0.day > $1.day }
    }

    private func catches(for t: Trip) -> [CatchRecord] { allCatches.filter { $0.tripID == t.id } }
    private func rituals(for t: Trip) -> [RitualEvent] { allRituals.filter { $0.tripID == t.id } }

    var body: some View {
        NavigationStack {
            if trips.isEmpty && legacyDays.isEmpty {
                ContentUnavailableView("No trips yet", systemImage: "fish",
                    description: Text("Start a trip and log catches to see summaries."))
            } else {
                List {
                    if !trips.isEmpty {
                        Section("Trips") {
                            ForEach(trips) { t in
                                NavigationLink {
                                    TripDetailView(trip: t,
                                                   title: t.name,
                                                   subtitle: dateRange(t),
                                                   catches: catches(for: t),
                                                   rituals: rituals(for: t))
                                } label: {
                                    tripRow(name: t.name,
                                            sub: dateRange(t),
                                            open: t.endTs == nil,
                                            catches: catches(for: t),
                                            rituals: rituals(for: t))
                                }
                            }
                        }
                    }
                    if !legacyDays.isEmpty {
                        Section("Earlier") {
                            ForEach(legacyDays, id: \.day) { d in
                                NavigationLink {
                                    TripDetailView(trip: nil,
                                                   title: d.day.formatted(.dateTime.month().day().year()),
                                                   subtitle: "Untripped",
                                                   catches: d.catches,
                                                   rituals: [])
                                } label: {
                                    tripRow(name: d.day.formatted(.dateTime.month(.abbreviated).day()),
                                            sub: "Untripped",
                                            open: false,
                                            catches: d.catches,
                                            rituals: [])
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Summary")
            }
        }
    }

    private func dateRange(_ t: Trip) -> String {
        let start = t.startTs.formatted(.dateTime.month(.abbreviated).day())
        if let e = t.endTs {
            let end = e.formatted(.dateTime.month(.abbreviated).day())
            return start == end ? start : "\(start)–\(end)"
        }
        return "\(start) · open"
    }

    private func tripRow(name: String, sub: String, open: Bool,
                         catches: [CatchRecord], rituals: [RitualEvent]) -> some View {
        let landed = catches.filter { $0.type == "caught" || $0.type == "release" }.count
        let beers = rituals.filter { $0.kind == "beer" }.count
        let tributes = rituals.filter { $0.kind == "tribute" }.count
        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(name).font(.subheadline.weight(.semibold))
                if open {
                    Text("OPEN").font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Color.green.opacity(0.2), in: Capsule()).foregroundStyle(.green)
                }
                Spacer()
                Text(sub).font(.caption2).foregroundStyle(.secondary)
            }
            Text("\(landed) landed · \(catches.count) events · \(beers) 🍺 · \(tributes) 🔱")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Trip detail

struct TripDetailView: View {
    @Environment(\.modelContext) private var ctx
    let trip: Trip?
    let title: String
    let subtitle: String
    let catches: [CatchRecord]
    let rituals: [RitualEvent]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let trip {
                    TextField("Trip name", text: Binding(
                        get: { trip.name },
                        set: { trip.name = $0; try? ctx.save() }))
                        .font(.title3.weight(.semibold))
                        .textFieldStyle(.roundedBorder)
                } else {
                    Text(title).font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                statRow
                ritualsCard
                if let big = biggest { biggestCard(big) }
                speciesCard
                tideCard
                currentCard
                conditionsCard
            }
            .padding(.horizontal)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: stats
    private var landed: [CatchRecord] { catches.filter { $0.type == "caught" } }
    private var released: [CatchRecord] { catches.filter { $0.type == "release" } }
    private var lost: [CatchRecord] { catches.filter { $0.type == "lost" } }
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

    private var ritualsCard: some View {
        let beers = rituals.filter { $0.kind == "beer" }.count
        let tributes = rituals.filter { $0.kind == "tribute" }.count
        let total = beers + tributes
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("SUPERSTITION").font(.system(size: 9, weight: .semibold)).foregroundStyle(.orange)
                Text("\(total) beers · \(tributes) with tribute")
                    .font(.subheadline.weight(.medium))
            }
            Spacer()
            Text("🍺\(beers)  🔱\(tributes)").font(.title3)
        }
        .padding(12)
        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }

    private var biggest: CatchRecord? {
        catches.filter { $0.lengthIn != nil }.max { ($0.lengthIn ?? 0) < ($1.lengthIn ?? 0) }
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

    private var speciesCard: some View {
        let counts = Dictionary(grouping: landed.compactMap { $0.species }) { $0 }
            .mapValues { $0.count }.sorted { $0.value > $1.value }
        return counts.isEmpty ? AnyView(EmptyView()) : AnyView(barCard("Species landed", counts, .blue))
    }

    private var tideCard: some View {
        let counts = Dictionary(grouping: catches.compactMap { tideKey($0.tide) }) { $0 }
            .mapValues { $0.count }.sorted { $0.value > $1.value }
        return counts.isEmpty ? AnyView(EmptyView()) : AnyView(barCard("Events by tide", counts, .teal))
    }

    private func tideKey(_ s: String?) -> String? {
        guard let s else { return nil }
        if s.hasPrefix("↑") { return "Rising" }
        if s.hasPrefix("↓") { return "Falling" }
        if s.hasPrefix("HI") { return "High" }
        if s.hasPrefix("LO") { return "Low" }
        return s.components(separatedBy: " ").first
    }

    private var currentCard: some View {
        let withCur = catches.filter { $0.currentDir != nil }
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
                        Text(String(format: "%.1f mph", r.avg.ktsToMph)).font(.subheadline.weight(.medium)).foregroundStyle(.blue)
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
        let temps = catches.compactMap { $0.waterTempF }
        let winds = catches.compactMap { $0.windMph }
        let airs = catches.compactMap { $0.airTempF }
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
