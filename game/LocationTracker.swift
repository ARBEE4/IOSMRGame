//
//  LocationTracker.swift
//  game
//
//  Knows where the player is (GPS), for the Go World map and for remembering where each AR photo was taken.
//  One shared tracker for the whole app: LocationTracker.shared (first used on the main thread).
//  The first time start() runs, iOS asks "Allow location?" (the text is set in the project settings).
//  While the cat leads the way (CatGuide.swift), setGuiding(true) makes the position more exact.
//

import Foundation     // NSObject
import CoreLocation   // CLLocationManager, CLLocation
import Observation    // @Observable: SwiftUI redraws when lastLocation changes (the cat guide needs this)

@Observable                                         // SwiftUI can watch lastLocation → the map reacts when you move
final class LocationTracker: NSObject, CLLocationManagerDelegate {
    static let shared = LocationTracker()           // the one tracker everyone uses

    private let manager = CLLocationManager()       // Apple's location service
    private(set) var lastLocation: CLLocation?      // the newest position (nil until the first one arrives)

    private override init() {
        super.init()                                                   // NSObject's own setup first
        manager.delegate = self                                        // send location news to this class
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters  // about 10 m is enough for a map spot (uses less battery than "best")
        manager.distanceFilter = 10                                    // only report again after moving 10 m (saves battery)
    }

    // Start getting the position. The first time, iOS asks "Allow location?".
    func start() {
        let status = manager.authorizationStatus                       // what the player chose before
        if status == .notDetermined {                                  // never asked yet?
            manager.requestWhenInUseAuthorization()                    // show "Allow location?" (only while the app is open)
        }
        manager.startUpdatingLocation()                                // send positions (works once location is allowed)
    }

    // While the cat leads the way (CatGuide.swift): a more exact position, more often.
    // Afterwards back to the battery-saving settings above.
    func setGuiding(_ isGuiding: Bool) {
        if isGuiding {                                                 // the cat is leading
            manager.desiredAccuracy = kCLLocationAccuracyBest          // as exact as the phone can
            manager.distanceFilter = 3                                 // report every 3 m → the cat moves smoothly
        } else {                                                       // normal map use
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters  // about 10 m (saves battery)
            manager.distanceFilter = 10                                // report every 10 m
        }
        manager.startUpdatingLocation()                                // use the new settings (harmless if already running)
    }

    // ── CLLocationManagerDelegate: iOS calls these ──────────────────

    // New position(s) arrived; the last one in the list is the newest
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let newest = locations.last {                               // at least one position?
            lastLocation = newest                                      // remember the newest
        }
    }

    // The player answered "Allow location?" (or changed it later in Settings)
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus                       // the new answer
        if status == .authorizedWhenInUse || status == .authorizedAlways {  // allowed?
            manager.startUpdatingLocation()                            // → start sending positions
        }
    }

    // Getting the position failed (e.g. no signal for a moment); the last known position is kept
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("⚠️ Location error: \(error.localizedDescription)")       // see Xcode's console
    }
}
