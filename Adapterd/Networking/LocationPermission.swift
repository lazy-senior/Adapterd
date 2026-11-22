//
//  LocationPermission.swift
//  Adapterd
//

import Foundation
import CoreLocation
import Combine

/// macOS only hands out Wi-Fi SSIDs/BSSIDs to apps with location access.
/// This tracks the authorization state and asks for it on first launch.
@MainActor
final class LocationPermission: NSObject, ObservableObject {
    @Published private(set) var status: CLAuthorizationStatus = .notDetermined

    /// Called whenever the authorization changes (e.g. to rescan with SSIDs).
    var onChange: (() -> Void)?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        status = manager.authorizationStatus
    }

    var isAuthorized: Bool {
        switch status {
        case .notDetermined, .denied, .restricted:
            return false
        default:
            return true
        }
    }

    var canRequest: Bool {
        status == .notDetermined
    }

    func requestIfNeeded() {
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    static let privacySettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
    )!
}

extension LocationPermission: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        Task { @MainActor in
            guard self.status != newStatus else { return }
            self.status = newStatus
            self.onChange?()
        }
    }
}
