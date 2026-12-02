//
//  AdapterdApp.swift
//  Adapterd
//

import SwiftUI
import AppKit

@main
struct AdapterdApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var monitor = NetworkMonitor.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(monitor: monitor, location: monitor.location)
        } label: {
            MenuBarLabel(monitor: monitor)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // The app is the host for the unit tests; don't scan or ask for
        // permissions while tests run (e.g. on CI).
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        NotificationService.requestAuthorization()
        NetworkMonitor.shared.start()
    }
}

/// Menu bar icon reflecting the current Wi-Fi state, plus the SSID.
struct MenuBarLabel: View {
    @ObservedObject var monitor: NetworkMonitor

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbolName)
            if let ssid = monitor.wifiDetail?.ssid {
                Text(ssid)
            }
        }
        .accessibilityLabel(Loc.Picker.wifi)
    }

    private var symbolName: String {
        // Without location access the SSID is hidden, so "disconnected" is unknown.
        guard monitor.location.isAuthorized else { return "wifi" }
        guard let detail = monitor.wifiDetail else { return "wifi.slash" }
        if monitor.isConnectedToHotspot { return "personalhotspot" }
        return detail.bars > 0.33 ? "wifi" : "wifi.exclamationmark"
    }
}
