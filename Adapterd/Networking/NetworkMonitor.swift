//
//  NetworkMonitor.swift
//  Adapterd
//

import Foundation
import CoreWLAN
import Combine
import os

private let log = Logger(subsystem: "me.boening.Adapterd", category: "monitor")

@MainActor
final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    @Published var networkAdapters: [NetworkInterfaceInfo] = []
    @Published var seenWifiNetworks: Set<CWNetwork> = []
    @Published var knownSSIDs: Set<String> = []
    /// SSIDs that advertised themselves as a Personal Hotspot in a scan.
    @Published var hotspotSSIDs: Set<String> = []
    @Published var connectedWifi: String = ""
    @Published var isLoading = false

    @Published var wifiDetail: WiFiConnectionDetail?
    @Published var isWiFiPoweredOn = true
    @Published var gatewayInfo: NetworkServiceInfo?
    @Published var latencyMs: Int?
    @Published var signalHistory: [SignalSample] = []

    let location = LocationPermission()

    /// How often to refresh. While the panel is closed only the cheap
    /// "current connection" read runs (for the icon and notifications); the
    /// Wi-Fi scan, adapter list, gateway and latency only run while it is open.
    private let refreshInterval: TimeInterval = 10

    private var timer: Timer?
    private var isPanelVisible = false
    private var isRefreshing = false
    private var pendingFullRefresh = false
    private var previousSSID: String?
    private var weakSignal = WeakSignalDetector()

    func start() {
        guard timer == nil else { return }

        location.onChange = { [weak self] in
            Task { await self?.refresh() }
        }
        location.requestIfNeeded()

        Task { await refresh(full: true) }

        timer = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Called by the menu bar panel when it opens or closes.
    func setPanelVisible(_ visible: Bool) {
        guard visible != isPanelVisible else { return }
        log.debug("Panel visible: \(visible)")
        isPanelVisible = visible
        if visible {
            Task { await refresh(full: true) }
        }
    }

    /// Refreshes everything while the panel is open, otherwise only the
    /// current connection. Pass `full: true` to force a complete refresh.
    func refresh(full: Bool? = nil) async {
        let full = full ?? isPanelVisible
        log.debug("Refresh (full: \(full))")

        // A refresh can be requested while another one is still running (timer,
        // panel opening, after connecting). Never run two at once, but don't
        // lose a requested full refresh either.
        guard !isRefreshing else {
            if full { pendingFullRefresh = true }
            return
        }
        isRefreshing = true

        if full, networkAdapters.isEmpty, seenWifiNetworks.isEmpty {
            isLoading = true
        }

        // All blocking system calls happen here, off the main thread.
        let snapshot = await Task.detached(priority: .utility) {
            full ? NetworkSnapshot.captureFull() : NetworkSnapshot.captureConnection()
        }.value

        var latency: Int?
        if full, let targets = snapshot.serviceInfo?.latencyTargets, !targets.isEmpty {
            latency = await NetworkManager.gatewayLatencyMillis(to: targets)
        }

        apply(snapshot, latency: latency)

        isRefreshing = false
        if pendingFullRefresh {
            pendingFullRefresh = false
            await refresh(full: true)
        }
    }

    var isConnectedToHotspot: Bool {
        wifiDetail.map { hotspotSSIDs.contains($0.ssid) } ?? false
    }

    private func apply(_ snapshot: NetworkSnapshot, latency: Int?) {
        let detail = snapshot.detail

        wifiDetail = detail
        connectedWifi = detail?.ssid ?? ""
        isWiFiPoweredOn = snapshot.isPoweredOn

        if snapshot.isFull {
            networkAdapters = snapshot.adapters
            seenWifiNetworks = snapshot.networks
            knownSSIDs = snapshot.knownSSIDs
            // Keep the connected hotspot even if it was missed in this scan, so
            // the menu bar icon doesn't flicker.
            let scannedHotspots = Set(snapshot.networks.filter(\.isPersonalHotspot).compactMap(\.ssid))
            hotspotSSIDs = scannedHotspots.union(hotspotSSIDs.filter { $0 == detail?.ssid })
            gatewayInfo = snapshot.serviceInfo
            latencyMs = latency
            isLoading = false
        }

        if let detail {
            signalHistory.append(SignalSample(timestamp: Date(), rssi: detail.rssi, bars: detail.bars))
            while signalHistory.count > 60 {
                signalHistory.removeFirst()
            }
        }

        if weakSignal.update(rssi: detail?.rssi), let detail {
            NotificationService.notify(
                title: Loc.Notification.weakTitle,
                message: detail.ssid
            )
        }

        if ConnectionEvents.shouldNotifyDisconnect(
            previousSSID: previousSSID,
            currentSSID: detail?.ssid,
            isPoweredOn: snapshot.isPoweredOn,
            canReadSSID: location.isAuthorized
        ) {
            NotificationService.notify(
                title: Loc.Notification.disconnectedTitle,
                message: Loc.Notification.disconnectedMessage
            )
        }
        previousSSID = detail?.ssid
    }
}

/// Everything one refresh reads from the system, gathered on a background thread.
///
/// `CWNetwork` is not marked `Sendable`, but the scan results are immutable
/// snapshots that are only read after being handed to the main actor.
nonisolated private struct NetworkSnapshot: @unchecked Sendable {
    let isFull: Bool
    let isPoweredOn: Bool
    let detail: WiFiConnectionDetail?
    var adapters: [NetworkInterfaceInfo] = []
    var networks: Set<CWNetwork> = []
    var knownSSIDs: Set<String> = []
    var serviceInfo: NetworkServiceInfo?

    /// Cheap: current connection and radio state only (no scan).
    static func captureConnection() -> NetworkSnapshot {
        NetworkSnapshot(
            isFull: false,
            isPoweredOn: NetworkManager.isWiFiPoweredOn(),
            detail: NetworkManager.currentWiFiDetail()
        )
    }

    /// Expensive: includes a Wi-Fi scan, all adapters and the IP configuration.
    static func captureFull() -> NetworkSnapshot {
        NetworkSnapshot(
            isFull: true,
            isPoweredOn: NetworkManager.isWiFiPoweredOn(),
            detail: NetworkManager.currentWiFiDetail(),
            adapters: NetworkManager.getNetworkInterfaces(),
            networks: NetworkManager.visibleWiFiNetworks(),
            knownSSIDs: NetworkManager.knownWiFiSSIDs(),
            serviceInfo: NetworkManager.wifiServiceInfo()
        )
    }
}

struct SignalSample: Hashable, Identifiable {
    let id: UUID = UUID()
    let timestamp: Date
    let rssi: Int
    let bars: Double
}
