//
//  NetworkMonitor.swift
//  Adapterd
//

import Foundation
import CoreWLAN
import Network
import Combine

@MainActor
class NetworkMonitor: ObservableObject{

    @Published var networkAdapters: [NetworkInterfaceInfo] = []
    @Published var seenWifiNetworks: Set<CWNetwork> = []
    @Published var connectedWifi: String = ""
    @Published var isLoading = false

    @Published var wifiDetail: WiFiConnectionDetail?
    @Published var isWiFiEnabled = true
    @Published var gatewayInfo: NetworkServiceInfo?
    @Published var latencyMs: Int?
    @Published var signalHistory: [SignalSample] = []

    private var timer: Timer?
    private var previousSSID: String?
    private var notifiedWeak = false

    func start() async {
        await refresh()

        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            Task { @MainActor in
                await self.refresh()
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
        let shouldShowLoading = networkAdapters.isEmpty && seenWifiNetworks.isEmpty
        if shouldShowLoading {
            isLoading = true
        }

        let adapters = await Task.detached {
            await NetworkManager.getNetworkInterfaces()
        }.value

        let networks = await Task.detached{
            await NetworkManager.visibleWiFiNetworks()
        }.value

        let detail = await Task.detached {
            NetworkManager.currentWiFiDetail()
        }.value

        await MainActor.run {
            self.networkAdapters = adapters
            self.seenWifiNetworks = networks
            self.wifiDetail = detail
            self.connectedWifi = detail?.ssid ?? ""
            self.isLoading = false
        }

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

        if let service = NetworkManager.wifiServiceName(),
           let info = NetworkManager.networkInfo(service: service) {
            gatewayInfo = info
            if !info.gateway.isEmpty {
                latencyMs = NetworkManager.latencyMillis(to: info.gateway)
            }
        }
    }
}

struct SignalSample: Hashable, Identifiable {
    let id: UUID = UUID()
    let timestamp: Date
    let rssi: Int
    let bars: Double
}
