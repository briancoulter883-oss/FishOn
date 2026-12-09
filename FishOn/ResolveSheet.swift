//
//  ResolveSheet.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import SwiftUI
import Combine

struct ResolveSheet: View {
    let rod: String
    let fight: OpenFight?
    @ObservedObject var current: CurrentModel
    let onSave: (CatchRecord) -> Void
    let onDiscard: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var outcome = "caught"
    @State private var species = ""
    @State private var lengthIn: Double = 30
    @State private var method = "troll"
    @State private var tackleVals: [String: String] = [:]
    @State private var photo: UIImage? = nil
    @State private var showCamera = false
    @State private var estimating = false
    @State private var visionNote: String? = nil
    @State private var sizeMethod = "slider"

    private let speciesList = [
        "Blackfin tuna","Yellowfin tuna","Mahi-mahi","Rainbow runner",
        "Barracuda","Skipjack tuna","Wahoo",
        "Hogfish","Black grouper","Nassau grouper","Tiger grouper","Mutton snapper","Other"
    ]

    private var rodLabel: String {
        Tackle.positionForRod(rod) ?? rod
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Outcome") {
                    Picker("Outcome", selection: $outcome) {
                        Text("Landed").tag("caught")
                        Text("Released").tag("release")
                        Text("Lost").tag("lost")
                    }.pickerStyle(.segmented)
                }

                Section("Method") {
                    Picker("Method", selection: $method) {
                        ForEach(Tackle.methods, id: \.id) { Text($0.label).tag($0.id) }
                    }
                }

                if outcome != "lost" {
                    Section("Species") {
                        Picker("Species", selection: $species) {
                            Text("Select…").tag("")
                            ForEach(speciesList, id: \.self) { Text($0).tag($0) }
                        }
                    }
                    Section("Length: \(Int(lengthIn))\"") {
                        Slider(value: $lengthIn, in: 8...80, step: 0.5)
                    }
                    Section("Photo") {
                        if let photo {
                            Image(uiImage: photo)
                                .resizable().scaledToFit()
                                .frame(maxHeight: 160)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        Button {
                            showCamera = true
                        } label: {
                            Label(photo == nil ? "Photograph fish" : "Retake", systemImage: "camera")
                        }
                        if photo != nil && !species.isEmpty && species != "Other" {
                            Button {
                                estimateLength()
                            } label: {
                                if estimating {
                                    HStack { ProgressView(); Text("Estimating…") }
                                } else {
                                    Label("Estimate length (vision)", systemImage: "ruler")
                                }
                            }
                            .disabled(estimating)
                        }
                        if let note = visionNote {
                            Text(note).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Tackle") {
                    ForEach(Tackle.fields(for: method), id: \.id) { field in
                        if field.options.isEmpty {
                            TextField(field.label, text: binding(for: field.id))
                        } else {
                            Picker(field.label, selection: binding(for: field.id)) {
                                Text("—").tag("")
                                ForEach(field.options, id: \.self) { Text($0).tag($0) }
                            }
                        }
                    }
                }

                if let f = fight {
                    Section("Conditions at strike") {
                        LabeledContent("Struck", value: f.strikeTs.formatted(date: .omitted, time: .shortened))
                        if let t = f.snapshot.tide { LabeledContent("Tide", value: t) }
                        if let c = f.snapshot.currentKts {
                            LabeledContent("Current", value: String(format: "%.1f mph %@", c.ktsToMph, f.snapshot.currentDir ?? ""))
                        }
                    }
                }

                Section {
                    Button(role: .destructive) { onDiscard(); dismiss() } label: {
                        Label("Hit by mistake — clear", systemImage: "trash")
                    }
                }
            }
            .navigationTitle(rodLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Keep fighting") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") { save() }
                        .disabled(outcome != "lost" && species.isEmpty)
                }
            }
            .onAppear {
                // Pre-fill trolling position from the struck rod
                if method == "troll", let pos = Tackle.positionForRod(rod) {
                    tackleVals["position"] = pos
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { img in photo = img }
                    .ignoresSafeArea()
            }
        }
    }

    private func binding(for id: String) -> Binding<String> {
        Binding(get: { tackleVals[id] ?? "" }, set: { tackleVals[id] = $0 })
    }

    private func save() {
        let rec = CatchRecord(type: outcome, rod: rod, strikeTs: fight?.strikeTs)
        rec.fishingMethod = method
        let cleaned = tackleVals.filter { !$0.value.isEmpty }
        rec.tackle = cleaned.isEmpty ? nil : cleaned
        if let s = fight?.strikeTs { rec.fightSecs = Int(Date().timeIntervalSince(s)) }
        if outcome != "lost" {
            rec.species = species
            rec.lengthIn = lengthIn
            rec.weightLb = weight(species: species, lengthIn: lengthIn)
            rec.sizeMethod = "slider"
        }
        if let photo, let data = photo.jpegData(compressionQuality: 0.7) {
            rec.photo = data
        }
        if let s = fight?.snapshot {
            rec.lat = s.lat; rec.lon = s.lon
            rec.moon = s.moon; rec.sun = s.sun
            rec.tide = s.tide; rec.tideSource = s.tideSource
            rec.tideNowFt = s.tideNowFt; rec.tideNextFt = s.tideNextFt
            rec.heading = s.heading; rec.rpm = s.rpm; rec.stw = s.stw
            rec.depthFt = s.depthFt; rec.waterTempF = s.waterTempF
            rec.engTempF = s.engTempF; rec.altVolts = s.altVolts; rec.engHours = s.engHours
            rec.currentKts = s.currentKts; rec.currentSet = s.currentSet; rec.currentDir = s.currentDir
            rec.airTempF = s.airTempF; rec.cloudPct = s.cloudPct; rec.windMph = s.windMph
            rec.sogKts = s.sogKts; rec.cogDeg = s.cogDeg
        }
        onSave(rec)
        dismiss()
    }

    private func weight(species: String, lengthIn: Double) -> Double? {
        let coeff: [String:(Double,Double)] = [
            "Blackfin tuna":(0.00000802,3.152),"Yellowfin tuna":(0.0000192,2.994),
            "Mahi-mahi":(0.0000129,2.962),"Rainbow runner":(0.0000064,3.062),
            "Barracuda":(0.0000031,3.076),"Skipjack tuna":(0.0000151,2.991),
            "Wahoo":(0.00000218,3.130),"Hogfish":(0.000012,2.98),
            "Black grouper":(0.000011,3.09),"Nassau grouper":(0.0000105,3.08),
            "Tiger grouper":(0.00001,3.07),"Mutton snapper":(0.0000095,3.06)
        ]
        guard let (a,b) = coeff[species] else { return nil }
        let cm = lengthIn*2.54
        return ((a*pow(cm,b)*2.20462)*10).rounded()/10
    }
    private func estimateLength() {
        guard let img = photo else { return }
        estimating = true
        visionNote = nil
        Task {
            do {
                let est = try await VisionService.estimateLength(
                    image: img, species: species, hatchWidthIn: current.hatchWidthIn)
                await MainActor.run {
                    lengthIn = est.lengthIn
                    sizeMethod = "vision"
                    visionNote = "Vision: \(est.lengthIn)\" (\(est.confidence)) — \(est.notes)"
                    estimating = false
                }
            } catch {
                await MainActor.run {
                    visionNote = "Vision unavailable — use slider"
                    estimating = false
                }
            }
        }
    }
}
