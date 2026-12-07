//
//  RootView.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var ctx

    @StateObject private var boat = BoatModel()
    @StateObject private var loc = LocationManager()
    @StateObject private var tide = TideService()
    @StateObject private var weather = WeatherService()
    @StateObject private var current = CurrentModel()
    @StateObject private var fights = FightStore()

    @State private var fetchedForFix = false
    @State private var resolving: String? = nil   // rod being resolved

    var body: some View {
        TabView {
            fishingTab
                .tabItem { Label("Fish", systemImage: "fish") }
            
            SummaryView()
                .tabItem { Label("Summary", systemImage: "chart.bar") }
            
            SetupView(boat: boat, loc: loc, current: current, tide: tide)
                .tabItem { Label("Setup", systemImage: "gearshape") }
        }
        .onAppear { boat.startDemo(); loc.start() }
        .onChange(of: loc.hasFix) { _, has in
            if has && !fetchedForFix { fetchedForFix = true; fetchEnv() }
        }
        .sheet(item: Binding(
            get: { resolving.map { IdentifiedRod(id: $0) } },
            set: { resolving = $0?.id }
        )) { rod in
            ResolveSheet(rod: rod.id,
                         fight: fights.fight(for: rod.id),
                         current: current,
                         onSave: { rec in saveCatch(rec, rod: rod.id) },
                         onDiscard: { fights.clear(rod: rod.id); resolving = nil })
        }
    }

    private var fishingTab: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    instrumentStrip
                    boatSpread
                    currentCard
                    envGrid
                    Divider()
                    HStack {
                        Text("TODAY'S LOG").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Spacer()
                    }
                    LogView()
                }
                .padding(.horizontal)
            }
            .navigationTitle("Fish On")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    private var headingDisplay: Double? {
        guard let u = boat.data.headingUpdated,
              Date().timeIntervalSince(u) < 5 else { return nil }  // stale > 5s → "—"
        return boat.data.heading
    }
    // MARK: - Sections

    private var instrumentStrip: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
            instr("HDG", headingDisplay, "°T", 0)
            instr("SOG", loc.sogKts.map { $0 * 1.15078 }, "mph", 1)
            instr("RPM", boat.data.rpm, "", 0)
            instr("DEPTH", boat.data.depthFt, "ft", 0)
            instr("WATER", boat.data.waterTempF, "°F", 0)
            instr("COG", loc.cogDeg, "°T", 0)
        }
    }

    private var boatSpread: some View {
        BoatSpreadView(fights: fights) { rod in
            if fights.fight(for: rod) != nil {
                resolving = rod                    // tap a fighting rod → resolve
            } else {
                let snap = SnapshotBuilder.make(boat: boat, loc: loc, tide: tide,
                                                weather: weather, current: current)
                fights.strike(rod: rod, snapshot: snap)   // new strike
            }
        }
    }

    private var currentCard: some View {
        let txt: String = {
            if let c = current.current(rpm: boat.data.rpm, headingDeg: boat.data.heading,
                                       sogKts: loc.sogKts, cogDeg: loc.cogDeg) {
                return String(format: "%.2f kts · %@ (%.0f°)", c.speedKts, c.dir, c.setDeg)
            }
            return "— below 3 mph (not trolling)"
        }()
        return HStack {
            Image(systemName: "water.waves")
            VStack(alignment: .leading, spacing: 2) {
                Text("CURRENT").font(.caption2).foregroundStyle(.secondary)
                Text(txt).font(.subheadline.weight(.medium))
            }
            Spacer()
        }
        .padding(10)
        .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
    }

    private var envGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
            envCard("Moon", EnvCalc.moonPhase())
            envCard("Sun", sunValue)
            envCard("Tide", tideValue)
            envCard("Weather", weatherValue)
        }
    }

    // MARK: - Cards

    private func instr(_ label: String, _ v: Double?, _ unit: String, _ dp: Int) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
            Text(v.map { String(format: "%.\(dp)f", $0) } ?? "—").font(.system(.title3, design: .rounded).weight(.semibold))
            Text(unit).font(.system(size: 9)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func envCard(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased()).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
            Text(value).font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Derived

    private var sunValue: String {
        guard let la = loc.lat, let lo = loc.lon else { return "needs GPS" }
        return EnvCalc.sunText(Date(), lat: la, lon: lo)
    }
    private var tideValue: String {
        guard let la = loc.lat, let lo = loc.lon else { return "needs GPS" }
        return tide.display(at: Date().timeIntervalSince1970*1000, lat: la, lon: lo)
    }
    private var weatherValue: String {
        guard weather.available, let t = weather.weather.tempF else { return "—" }
        return "\(Int(t.rounded()))°F · \(weather.weather.desc)"
    }

    // MARK: - Actions

    private func fetchEnv() {
        guard let la = loc.lat, let lo = loc.lon else { return }
        Task {
            if tide.needsRefresh { await tide.refresh() }
            await weather.refresh(lat: la, lon: lo)
        }
    }

    private func saveCatch(_ rec: CatchRecord, rod: String) {
        ctx.insert(rec)
        try? ctx.save()
        fights.clear(rod: rod)
        resolving = nil
    }
}

struct IdentifiedRod: Identifiable { let id: String }
