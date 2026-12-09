//
//  NMEASource.swift
//  FishOn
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
    @Published var smoothedHeading: Double? = nil   // circular-EMA heading

    private var hdgSin = 0.0, hdgCos = 0.0, hdgInit = false
    private var source: NMEASource?

    private func apply(_ d: BoatData) {
        self.data = d
        if let h = d.heading {
            let a = Smoothing.alpha(), rad = Double.pi/180
            let s = sin(h*rad), c = cos(h*rad)
            if !hdgInit { hdgSin = s; hdgCos = c; hdgInit = true }
            else { hdgSin = hdgSin*(1-a) + s*a; hdgCos = hdgCos*(1-a) + c*a }
            var deg = atan2(hdgSin, hdgCos) * 180 / Double.pi
            deg = (deg + 360).truncatingRemainder(dividingBy: 360)
            smoothedHeading = deg
        }
    }

    // Start whichever mode was last used (default Live).
    func startPreferred() {
        let wantLive = UserDefaults.standard.object(forKey: "sourceLive") as? Bool ?? true
        wantLive ? startLive() : startDemo()
    }

    func startDemo() {
        stop()
        live = false
        status = "demo"
        UserDefaults.standard.set(false, forKey: "sourceLive")
        let s = DemoSource { [weak self] d in self?.apply(d) }
        source = s
        s.start()
    }

    func startLive() {
        stop()
        live = true
        status = "connecting…"
        UserDefaults.standard.set(true, forKey: "sourceLive")
        let s = LiveTCPSource(
            onData: { [weak self] d in self?.apply(d) },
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

extension Double {
    var ktsToMph: Double { self * 1.15078 }
}
