//
//  NetworkMonitor.swift
//  Adapterd
//

import Foundation
import CoreWLAN
import Combine

@MainActor
final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    @Published var networkAdapters: [NetworkInterfaceInfo] = []
    @Published var seenWifiNetworks: Set<CWNetwork> = []
    @Published var knownSSIDs: Set<String> = []
    @Published var connectedWifi: String = ""
    @Published var isLoading = false

    @Published var wifiDetail: WiFiConnectionDetail?
    @Published var isWiFiEnabled = true
    @Published var gatewayInfo: NetworkServiceInfo?
    @Published var latencyMs: Int?
    @Published var signalHistory: [SignalSample] = []

    let location = LocationPermission()

    private var timer: Timer?
    private var isRefreshing = false
    private var previousSSID: String?
    private var notifiedWeak = false

    func start() {
        guard timer == nil else { return }

        location.onChange = { [weak self] in
            Task { await self?.refresh() }
        }
        location.requestIfNeeded()

        Task { await refresh() }

        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // Local UI-only state: CoreWLAN's RF enable/disable is not exposed to
    // sandboxed apps in this SDK, so the toggle only changes what is shown.
    func setWiFiEnabled(_ enabled: Bool) {
        isWiFiEnabled = enabled
    }

    func refresh() async {
        // A manual refresh (e.g. after connecting) can overlap with the timer.
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        if networkAdapters.isEmpty && seenWifiNetworks.isEmpty {
            isLoading = true
        }

        // All blocking system calls happen here, off the main thread.
        let snapshot = await Task.detached(priority: .utility) {
            NetworkSnapshot.capture()
        }.value

        var latency: Int?
        if let gateway = snapshot.serviceInfo?.gateway, !gateway.isEmpty {
            latency = await NetworkManager.latencyMillis(to: gateway)
        }

        apply(snapshot, latency: latency)
    }

    private func apply(_ snapshot: NetworkSnapshot, latency: Int?) {
        let detail = snapshot.detail

        networkAdapters = snapshot.adapters
        seenWifiNetworks = snapshot.networks
        knownSSIDs = snapshot.knownSSIDs
        wifiDetail = detail
        connectedWifi = detail?.ssid ?? ""
        gatewayInfo = snapshot.serviceInfo
        latencyMs = latency
        isLoading = false

        if let detail {
            signalHistory.append(SignalSample(timestamp: Date(), rssi: detail.rssi, bars: detail.bars))
            while signalHistory.count > 60 {
                signalHistory.removeFirst()
            }

            if detail.bars <= 0.33 {
                if !notifiedWeak {
                    NotificationService.notify(
                        title: Loc.Notification.weakTitle,
                        message: detail.ssid
                    )
                    notifiedWeak = true
                }
            } else {
                notifiedWeak = false
            }
        }

        if previousSSID != nil, detail == nil {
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
    let adapters: [NetworkInterfaceInfo]
    let networks: Set<CWNetwork>
    let knownSSIDs: Set<String>
    let detail: WiFiConnectionDetail?
    let serviceInfo: NetworkServiceInfo?

    static func capture() -> NetworkSnapshot {
        NetworkSnapshot(
            adapters: NetworkManager.getNetworkInterfaces(),
            networks: NetworkManager.visibleWiFiNetworks(),
            knownSSIDs: NetworkManager.knownWiFiSSIDs(),
            detail: NetworkManager.currentWiFiDetail(),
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
