//
//  NMEASource.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import Combine

protocol NMEASource {
    func start()
    func stop()
}

// Replays real captured YD sentences on a loop, so the whole app
// is testable at home with no boat.
final class DemoSource: NMEASource {
    private let onData: (BoatData) -> Void
    private var data = BoatData()
    private var timer: Timer?
    private var idx = 0

    // A slice of your real capture (engines running).
    private let lines = [
        "$YDHDG,214.7,,,,*54",
        "$YDRPM,E,0,656.2,,A*63",
        "$YDRPM,E,1,656.2,,A*62",
        "$YDDBT,8.4,f,2.59,M,1.41,F*0A",
        "$YDMTW,33.1,C*0F",
        "$YDXDR,C,48.0,C,Engine#0,R,0.00038,l,Fuel#0,U,14.5,V,Alternator#0*68",
        "$YDXDR,G,861.66,,EngineHours#0*6B",
        "$YDHDG,213.9,,,,*5A",
        "$YDRPM,E,0,658.0,,A*6F",
        "$YDDBT,8.6,f,2.62,M,1.43,F*0E"
    ]

    init(onData: @escaping (BoatData) -> Void) { self.onData = onData }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            guard let self else { return }
            let line = self.lines[self.idx % self.lines.count]
            self.idx += 1
            if NMEAParser.apply(line, to: &self.data) {
                let snapshot = self.data
                DispatchQueue.main.async { self.onData(snapshot) }
            }
        }
    }
    func stop() { timer?.invalidate(); timer = nil }
}

// Observable model the UI watches.
final class BoatModel: ObservableObject {
    @Published var data = BoatData()
    @Published var status = "idle"
    @Published var live = false
    private var source: NMEASource?

    func startDemo() {
        stop()
        live = false
        status = "demo"
        let s = DemoSource { [weak self] d in self?.data = d }
        source = s
        s.start()
    }

    func startLive() {
        stop()
        live = true
        status = "connecting…"
        let s = LiveTCPSource(
            onData: { [weak self] d in self?.data = d },
            onStatus: { [weak self] st in self?.status = st }
        )
        source = s
        s.start()
    }

    func stop() {
        source?.stop()
        source = nil
    }
}
