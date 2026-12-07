//
//  LocationManager.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import Foundation
import CoreLocation
import Combine

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let mgr = CLLocationManager()

    @Published var lat: Double? = nil
    @Published var lon: Double? = nil
    @Published var sogKts: Double? = nil      // speed over ground, knots
    @Published var cogDeg: Double? = nil      // course over ground, degrees true
    @Published var hasFix = false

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
        // speed is m/s; negative means invalid
        sogKts = loc.speed >= 0 ? loc.speed * 1.94384 : nil
        // course is degrees; negative means invalid (e.g. stationary)
        cogDeg = loc.course >= 0 ? loc.course : nil
        hasFix = true
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        // keep last known; CoreLocation retries on its own
    }
}
