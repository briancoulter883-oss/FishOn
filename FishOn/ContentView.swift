//
//  ContentView.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var boat = BoatModel()
    @StateObject private var loc = LocationManager()
    @StateObject private var tide = TideService()
    @StateObject private var weather = WeatherService()
    @StateObject private var current = CurrentModel()

    @State private var fetchedForFix = false

    var body: some View {
        VStack(spacing: 14) {
            Text("Fish On — Test").font(.headline)
            Text("Source: \(boat.status) · Tide: \(tide.source)")
                .font(.caption).foregroundStyle(.secondary)

            Grid(horizontalSpacing: 18, verticalSpacing: 6) {
                numRow("Heading", boat.data.heading, "°T", 0)
                numRow("RPM", boat.data.rpm, "", 0)
                numRow("Depth", boat.data.depthFt, "ft", 1)
                numRow("Water", boat.data.waterTempF, "°F", 1)
                Divider().gridCellColumns(3)
                numRow("Lat", loc.lat, "", 5)
                numRow("Lon", loc.lon, "", 5)
                numRow("SOG", loc.sogKts, "kts", 1)
                numRow("COG", loc.cogDeg, "°T", 0)
                Divider().gridCellColumns(3)
                strRow("Moon", EnvCalc.moonPhase())
                strRow("Sun", sunValue)
                strRow("Tide", tideValue)
                strRow("Weather", weatherValue)
                Divider().gridCellColumns(3)
                strRow("Current", currentValue)
            }
            .font(.system(.body, design: .monospaced))

            HStack {
                Button("Demo") { boat.startDemo() }.buttonStyle(.bordered)
                Button("Live (boat)") { boat.startLive() }.buttonStyle(.borderedProminent)
                Button("Mark cal") {
                    if let r = boat.data.rpm, let s = loc.sogKts {
                        current.mark(rpm: r, sog: s)
                    }
                }.buttonStyle(.bordered)
            }
        }
        .padding()
        .onAppear { boat.startDemo(); loc.start() }
        .onDisappear { boat.stop(); loc.stop() }
        .onChange(of: loc.hasFix) { _, has in
            if has && !fetchedForFix { fetchedForFix = true; fetchEnv() }
        }
    }

    // MARK: - Derived environment strings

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
    private var currentValue: String {
        if let c = current.current(rpm: boat.data.rpm, headingDeg: boat.data.heading,
                                   sogKts: loc.sogKts, cogDeg: loc.cogDeg) {
            return String(format: "%.2f kts · %@ (%.0f°)", c.speedKts, c.dir, c.setDeg)
        }
        return "— (below 3 mph / not trolling)"
    }

    // MARK: - Fetch

    private func fetchEnv() {
        guard let la = loc.lat, let lo = loc.lon else { return }
        Task {
            if tide.needsRefresh { await tide.refresh() }
            await weather.refresh(lat: la, lon: lo)
        }
    }

    // MARK: - Row builders

    @ViewBuilder
    private func numRow(_ label: String, _ v: Double?, _ unit: String, _ dp: Int) -> some View {
        GridRow {
            Text(label).gridColumnAlignment(.trailing).foregroundStyle(.secondary)
            Text(v.map { String(format: "%.\(dp)f", $0) } ?? "—")
            Text(unit).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder
    private func strRow(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).gridColumnAlignment(.trailing).foregroundStyle(.secondary)
            Text(value).gridCellColumns(2)
        }
    }
}
