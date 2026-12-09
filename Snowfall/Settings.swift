import AppKit
import CoreLocation
import Observation
import ServiceManagement

/// The user's settings, kept in UserDefaults. The app reads them once per change
/// (through `onChange`), never per frame or per flake.
@MainActor @Observable
final class AppSettings {
    var values: SnowSettings {
        didSet {
            let clamped = values.clamped()
            if clamped != values { values = clamped }   // doesn't re-run didSet
            guard values != oldValue else { return }
            values.write { UserDefaults.standard.set($1, forKey: $0) }
            onChange?()
        }
    }
    @ObservationIgnored var onChange: (() -> Void)?

    /// The whole snow effect on or off (menu ❄︎ › Turn Snow Off/On, and Settings).
    /// Kept apart from `values`, so Restore Defaults doesn't turn it back on.
    var snowOn: Bool {
        didSet {
            guard snowOn != oldValue else { return }
            UserDefaults.standard.set(snowOn, forKey: SnowSwitch.key)
            onSnowOnChange?()
        }
    }
    @ObservationIgnored var onSnowOnChange: (() -> Void)?

    init() {
        values = SnowSettings(read: { UserDefaults.standard.object(forKey: $0) })
        snowOn = SnowSwitch.read(UserDefaults.standard.object(forKey: SnowSwitch.key))
    }
}

/// Where the Mac is, for sunrise and sunset. Asked for only when that daytime is
/// chosen; the last place found is kept, so it isn't asked for at every launch.
@MainActor @Observable
final class LocationStore {
    enum Status: Equatable { case unknown, locating, denied, failed, found }
    private(set) var status = Status.unknown
    private(set) var coordinate: CLLocationCoordinate2D?
    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private var finder: LocationFinder?

    private static let latKey = "location.latitude", lonKey = "location.longitude", dateKey = "location.date"

    init() {
        let d = UserDefaults.standard
        if d.object(forKey: Self.latKey) != nil {
            coordinate = CLLocationCoordinate2D(latitude: d.double(forKey: Self.latKey), longitude: d.double(forKey: Self.lonKey))
            status = .found
        }
    }

    /// Looks up the location if it's unknown or more than a week old.
    func refreshIfStale() {
        let last = UserDefaults.standard.object(forKey: Self.dateKey) as? Date ?? .distantPast
        if coordinate == nil || Date().timeIntervalSince(last) > 7 * 86400 { locate() }
    }

    /// Finds the current location once (asking for permission the first time).
    func locate() {
        guard finder == nil else { return }
        if coordinate == nil { status = .locating }
        let f = LocationFinder()
        finder = f
        f.find { [weak self] result in
            guard let self else { return }
            self.finder = nil
            switch result {
            case .found(let c): self.found(c)
            case .denied: self.finish(.denied)
            case .failed: self.finish(.failed)
            }
        }
    }

    private func found(_ c: CLLocationCoordinate2D) {
        let d = UserDefaults.standard
        d.set(c.latitude, forKey: Self.latKey)
        d.set(c.longitude, forKey: Self.lonKey)
        d.set(Date(), forKey: Self.dateKey)
        coordinate = c
        status = .found
        onChange?()
    }

    /// Without a new fix, a location found earlier is still good.
    private func finish(_ s: Status) {
        if coordinate == nil { status = s }
    }
}

/// Launch at login, through the system's login items (its state lives there, not in UserDefaults).
@MainActor @Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    private(set) var error: String?

    var enabled: Bool {
        get { status == .enabled || status == .requiresApproval }
        set {
            error = nil
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                self.error = error.localizedDescription
            }
            refresh()
        }
    }

    func refresh() { status = SMAppService.mainApp.status }
}

/// One location fix through CLLocationManager. Its delegate calls arrive on the main
/// thread, because the manager is created there.
@MainActor
final class LocationFinder: NSObject, CLLocationManagerDelegate {
    enum Result { case found(CLLocationCoordinate2D), denied, failed }
    private let manager = CLLocationManager()
    private var done: ((Result) -> Void)?

    func find(_ done: @escaping (Result) -> Void) {
        self.done = done
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()   // then the delegate call below
        case .denied, .restricted: finish(.denied)
        default: manager.requestLocation()
        }
    }

    private func finish(_ r: Result) {
        let d = done
        done = nil
        manager.delegate = nil
        d?(r)
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            guard done != nil else { return }
            switch status {
            case .notDetermined: break
            case .denied, .restricted: finish(.denied)
            default: self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let c = locations.last?.coordinate
        MainActor.assumeIsolated { finish(c.map(Result.found) ?? .failed) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let denied = (error as? CLError)?.code == .denied
        MainActor.assumeIsolated { finish(denied ? .denied : .failed) }
    }
}
