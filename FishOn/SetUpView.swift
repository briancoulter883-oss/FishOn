//
//  SetUpView.swift
//  FishOn
//
//  Created by Brian Coulter on 11/12/26.
//

import SwiftUI
import SwiftData

struct SetupView: View {
    @Query(sort: \CatchRecord.timestamp) private var allCatches: [CatchRecord]
    @State private var shareURL: URL? = nil
    @State private var showShare = false
    @ObservedObject var boat: BoatModel
    @ObservedObject var loc: LocationManager
    @ObservedObject var current: CurrentModel
    @ObservedObject var tide: TideService

    private var smoothingBinding: Binding<Int> {
        Binding(get: { UserDefaults.standard.object(forKey: "smoothLevel") as? Int ?? 2 },
                set: { UserDefaults.standard.set($0, forKey: "smoothLevel") })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Data source") {
                    HStack {
                        Text("Mode")
                        Spacer()
                        Text(boat.live ? "Live (boat)" : "Demo").foregroundStyle(.secondary)
                    }
                    Text("Status: \(boat.status)").font(.caption).foregroundStyle(.secondary)
                    Button(boat.live ? "Switch to Demo" : "Go Live (boat)") {
                        boat.live ? boat.startDemo() : boat.startLive()
                    }
                }

                Section {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Current RPM").font(.caption).foregroundStyle(.secondary)
                            Text(boat.data.rpm.map { String(format: "%.0f", $0) } ?? "—")
                                .font(.title3.monospacedDigit())
                        }
                        Spacer()
                        VStack(alignment: .leading) {
                            Text("Current SOG").font(.caption).foregroundStyle(.secondary)
                            Text(loc.sogKts.map { String(format: "%.1f mph", $0.ktsToMph) } ?? "—")
                                .font(.title3.monospacedDigit())
                        }
                    }
                    Button {
                        if let r = boat.data.rpm, let s = loc.sogKts {
                            current.mark(rpm: r, sog: s)
                        }
                    } label: {
                        Label("Mark this point", systemImage: "plus.circle.fill")
                    }
                    .disabled(boat.data.rpm == nil || loc.sogKts == nil)
                } header: {
                    Text("RPM calibration")
                } footer: {
                    Text("In calm water with no current, hold a steady RPM and tap Mark. SOG equals speed-through-water at zero current. Build 3–4 points across your troll range.")
                }

                if !current.points.isEmpty {
                    Section("Calibration points") {
                        ForEach(current.points.sorted { $0.rpm < $1.rpm }) { p in
                            HStack {
                                Text(String(format: "%.0f RPM", p.rpm))
                                Spacer()
                                Text(String(format: "%.1f mph", p.sog.ktsToMph)).foregroundStyle(.secondary)
                            }
                        }
                        .onDelete { idx in
                            let sorted = current.points.sorted { $0.rpm < $1.rpm }
                            idx.map { sorted[$0].id }.forEach { current.removePoint($0) }
                        }
                        Text(current.points.count >= 2
                             ? "Curve active — \(current.points.count) points."
                             : "Add one more point to activate the curve.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("GPS smoothing") {
                    Picker("Smoothing", selection: smoothingBinding) {
                        Text("Off").tag(0)
                        Text("Light").tag(1)
                        Text("Medium").tag(2)
                        Text("Heavy").tag(3)
                    }
                    Text("Damps speed/heading jitter from pitch and roll. Heavier is steadier but slower to react.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Tide station") {
                    HStack {
                        Text("Station")
                        Spacer()
                        Text(TideService.station).foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Source")
                        Spacer()
                        Text(tide.source).foregroundStyle(.secondary)
                    }
                }
                Section("Photo sizing") {
                    HStack {
                        Text("Hatch width")
                        Spacer()
                        TextField("inches", value: $current.hatchWidthIn, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 70)
                        Text("in").foregroundStyle(.secondary)
                    }
                }
                Section("Data") {
                    HStack {
                        Text("Total records")
                        Spacer()
                        Text("\(allCatches.count)").foregroundStyle(.secondary)
                    }
                    Button {
                        let csv = CSVExport.make(from: allCatches)
                        if let url = CSVExport.writeTempFile(csv) {
                            shareURL = url
                            showShare = true
                        }
                    } label: {
                        Label("Export CSV", systemImage: "square.and.arrow.up")
                    }
                    .disabled(allCatches.isEmpty)
                }
            }
            .navigationTitle("Setup")
            .sheet(isPresented: $showShare) {
                if let url = shareURL { ShareSheet(items: [url]) }
            }
        }
    }
}

