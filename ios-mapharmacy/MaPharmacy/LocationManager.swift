import SwiftUI
import CoreLocation
import Observation

/// Position réelle du téléphone (GPS).
@Observable
final class LocationManager: NSObject, CLLocationManagerDelegate {
    @ObservationIgnored private let manager = CLLocationManager()
    var location: CLLocation?
    var status: CLAuthorizationStatus = .notDetermined

    /// Hors de Guinée (ou sans GPS), les distances partent du centre de Conakry.
    var isOutsideArea: Bool {
        guard let location else { return false }
        return location.distance(from: CLLocation(latitude: Geo.fallback.latitude, longitude: Geo.fallback.longitude)) > 150_000
    }
    var coordinate: CLLocationCoordinate2D {
        guard let location, !isOutsideArea else { return Geo.fallback }
        return location.coordinate
    }
    var isAuthorized: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        status = manager.authorizationStatus
    }

    func start() {
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let last = locations.last { location = last }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if isAuthorized { manager.startUpdatingLocation() }
    }
}
