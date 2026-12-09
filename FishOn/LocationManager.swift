//
//  LocationManager.swift
//  FishOn
//

import Foundation
import CoreLocation
import Combine

// Shared smoothing strength. 0 Off, 1 Light, 2 Medium (default), 3 Heavy.
// Returns the EMA alpha (1.0 = no lag).
enum Smoothing {
    static func alpha() -> Double {
        let lvl = UserDefaults.standard.object(forKey: "smoothLevel") as? Int ?? 2
        switch lvl {
        case 0: return 1.0
        case 1: return 0.35
        case 3: return 0.09
        default: return 0.18
        }
    }
}

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let mgr = CLLocationManager()

    @Published var lat: Double? = nil
    @Published var lon: Double? = nil
    @Published var sogKts: Double? = nil      // smoothed speed over ground, knots
    @Published var cogDeg: Double? = nil      // smoothed course over ground, degrees true
    @Published var hasFix = false

    // Smoothing state
    private var sogBuf: [Double] = []         // median pre-filter (last 3 raw)
    private var sogS: Double? = nil           // EMA accumulator
    private var cogSin = 0.0, cogCos = 0.0, cogInit = false

    override init() {
        super.init()
        mgr.delegate = self
        mgr.desiredAccuracy = kCLLocationAccuracyBest
        mgr.distanceFilter = kCLDistanceFilterNone
    }

    func start() {
        mgr.requestWhenInUseAuthorization()
        mgr.startUpdatingLocation()
    }

    func stop() { mgr.stopUpdatingLocation() }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let loc = locs.last else { return }
        lat = loc.coordinate.latitude
        lon = loc.coordinate.longitude

        // SOG: median-of-3 to kill GPS spikes, then EMA to damp wave-induced jitter.
        if loc.speed >= 0 {
            let raw = loc.speed * 1.94384
            sogBuf.append(raw)
            if sogBuf.count > 3 { sogBuf.removeFirst() }
            let med = sogBuf.sorted()[sogBuf.count/2]
            let a = Smoothing.alpha()
            sogS = (sogS == nil) ? med : sogS! * (1 - a) + med * a
            sogKts = sogS
        } else {
            sogKts = nil
        }

        // COG: circular EMA (can't average 350° and 10° linearly).
        if loc.course >= 0 {
            let a = Smoothing.alpha(), rad = Double.pi/180
            let s = sin(loc.course * rad), c = cos(loc.course * rad)
            if !cogInit { cogSin = s; cogCos = c; cogInit = true }
            else { cogSin = cogSin*(1-a) + s*a; cogCos = cogCos*(1-a) + c*a }
            var d = atan2(cogSin, cogCos) * 180 / Double.pi
            d = (d + 360).truncatingRemainder(dividingBy: 360)
            cogDeg = d
        } else {
            cogDeg = nil
        }
        hasFix = true
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        // keep last known; CoreLocation retries on its own
    }
}
