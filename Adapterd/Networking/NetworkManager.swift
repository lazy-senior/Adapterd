//
//  NetworkManager.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import Foundation
import CoreWLAN
import SystemConfiguration
import Network

/// Wrappers around blocking CoreWLAN / SystemConfiguration calls.
///
/// The project uses `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so this type is
/// explicitly `nonisolated`: callers run these functions from a detached task to
/// keep Wi-Fi scans and other system calls off the main thread.
nonisolated enum NetworkManager {

    static func getNetworkInterfaces() -> [NetworkInterfaceInfo] {
        guard let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] else {
            return []
        }
        return interfaces.map(NetworkInterfaceInfo.init(interface:))
    }

    // MARK: Wi-Fi

    static func visibleWiFiNetworks() -> Set<CWNetwork> {
        guard let interface = CWWiFiClient.shared().interface() else {
            print("No default Wi-Fi interface available")
            return []
        }

        do {
            let networks = try interface.scanForNetworks(withName: nil)
            return preferredNetworksBySSID(from: networks)
        } catch {
            print("Wi-Fi scan failed:", error)
            return []
        }
    }

    static func knownWiFiSSIDs() -> Set<String> {
        guard let interface = CWWiFiClient.shared().interface(),
              let configuration = interface.configuration(),
              let profiles = configuration.networkProfiles.array as? [CWNetworkProfile] else {
            return []
        }

        return Set(profiles.compactMap(\.ssid))
    }

    static func currentWiFiDetail() -> WiFiConnectionDetail? {
        guard let interface = CWWiFiClient.shared().interface(),
              let ssid = interface.ssid(), !ssid.isEmpty else {
            return nil
        }

        let rssi = interface.rssiValue()
        let channel = interface.wlanChannel()

        return WiFiConnectionDetail(
            ssid: ssid,
            bssid: interface.bssid(),
            rssi: rssi,
            bars: signalBars(for: rssi),
            channelNumber: channel?.channelNumber,
            band: bandText(channel: channel)
        )
    }

    /// Joins the network with the given SSID. Scans for it first so the caller does
    /// not have to hand a (non-Sendable) `CWNetwork` across actors.
    ///
    /// `associate` blocks for several seconds, so this always runs off the main actor.
    @concurrent
    static func connect(toSSID ssid: String, password: String?) async throws {
        guard let interface = CWWiFiClient.shared().interface() else {
            throw NSError(
                domain: "NetworkManager",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "No Wi-Fi interface available"]
            )
        }

        let matches = try interface.scanForNetworks(withName: ssid)
        guard let network = preferredNetworksBySSID(from: matches).first(where: { $0.ssid == ssid }) else {
            throw NSError(
                domain: "NetworkManager",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Network \u{201C}\(ssid)\u{201D} is no longer in range"]
            )
        }

        try interface.associate(to: network, password: password)
    }

    // MARK: IP configuration

    /// IPv4 address, router and DNS for the Wi-Fi interface, read from the
    /// SystemConfiguration dynamic store (no `networksetup` subprocess needed).
    static func wifiServiceInfo() -> NetworkServiceInfo? {
        guard let bsdName = CWWiFiClient.shared().interface()?.interfaceName else {
            return nil
        }
        return serviceInfo(forBSDName: bsdName)
    }

    static func serviceInfo(forBSDName bsdName: String) -> NetworkServiceInfo? {
        guard let store = SCDynamicStoreCreate(nil, "Adapterd" as CFString, nil, nil),
              let keys = SCDynamicStoreCopyKeyList(store, "State:/Network/Service/[^/]+/IPv4" as CFString) as? [String] else {
            return nil
        }

        for key in keys {
            guard let ipv4 = SCDynamicStoreCopyValue(store, key as CFString) as? [String: Any],
                  ipv4["InterfaceName"] as? String == bsdName else {
                continue
            }

            let serviceKey = String(key.dropLast("/IPv4".count))
            let serviceDNS = SCDynamicStoreCopyValue(store, "\(serviceKey)/DNS" as CFString) as? [String: Any]
            let globalDNS = SCDynamicStoreCopyValue(store, "State:/Network/Global/DNS" as CFString) as? [String: Any]
            let dns = (serviceDNS?["ServerAddresses"] ?? globalDNS?["ServerAddresses"]) as? [String] ?? []

            return NetworkServiceInfo(
                ipAddress: (ipv4["Addresses"] as? [String])?.first ?? "",
                subnetMask: (ipv4["SubnetMasks"] as? [String])?.first ?? "",
                gateway: ipv4["Router"] as? String ?? "",
                dns: dns
            )
        }

        return nil
    }

    // MARK: Latency

    /// Time until a TCP connection to `host:port` is established, or `nil` on
    /// failure/timeout. Never blocks a thread while waiting.
    @concurrent
    static func latencyMillis(
        to host: String,
        port: UInt16 = 443,
        timeout: Duration = .seconds(2)
    ) async -> Int? {
        guard let endpointPort = NWEndpoint.Port(rawValue: port) else { return nil }

        let connection = NWConnection(host: NWEndpoint.Host(host), port: endpointPort, using: .tcp)
        let queue = DispatchQueue(label: "Adapterd.latency")
        let start = ContinuousClock.now

        let result: Int? = await withCheckedContinuation { continuation in
            let resumer = ResumeOnce(continuation)

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let elapsed = ContinuousClock.now - start
                    resumer.resume(Int(elapsed / .milliseconds(1)))
                case .failed, .cancelled:
                    resumer.resume(nil)
                default:
                    break
                }
            }
            connection.start(queue: queue)

            queue.asyncAfter(deadline: .now() + .milliseconds(Int(timeout / .milliseconds(1)))) {
                resumer.resume(nil)
            }
        }

        connection.cancel()
        return result
    }

    // MARK: Helpers

    private static func preferredNetworksBySSID(from networks: Set<CWNetwork>) -> Set<CWNetwork> {
        var preferredNetworks: [String: CWNetwork] = [:]

        for network in networks {
            guard let ssid = network.ssid, !ssid.isEmpty else {
                continue
            }

            if let currentNetwork = preferredNetworks[ssid] {
                if isPreferred(network, over: currentNetwork) {
                    preferredNetworks[ssid] = network
                }
            } else {
                preferredNetworks[ssid] = network
            }
        }

        return Set(preferredNetworks.values)
    }

    private static func isPreferred(_ network: CWNetwork, over currentNetwork: CWNetwork) -> Bool {
        let networkBandRank = bandRank(for: network)
        let currentBandRank = bandRank(for: currentNetwork)

        if networkBandRank != currentBandRank {
            return networkBandRank > currentBandRank
        }

        return network.rssiValue > currentNetwork.rssiValue
    }

    private static func bandRank(for network: CWNetwork) -> Int {
        switch network.wlanChannel?.channelBand {
        case .band6GHz:
            return 3
        case .band5GHz:
            return 2
        case .band2GHz:
            return 1
        case .bandUnknown, nil:
            return 0
        @unknown default:
            return 0
        }
    }

    private static func signalBars(for rssi: Int) -> Double {
        switch rssi {
        case let rssi where rssi >= -60:
            return 1.0
        case let rssi where rssi >= -75:
            return 0.66
        default:
            return 0.33
        }
    }

    /// `nil` means the band is unknown; the view supplies the localized label.
    private static func bandText(channel: CWChannel?) -> String? {
        switch channel?.channelBand {
        case .band6GHz:
            return "6 GHz"
        case .band5GHz:
            return "5 GHz"
        case .band2GHz:
            return "2 GHz"
        default:
            return nil
        }
    }
}

/// Resumes a continuation at most once (ready, failure and timeout race each other).
nonisolated private final class ResumeOnce<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Never>?

    init(_ continuation: CheckedContinuation<T, Never>) {
        self.continuation = continuation
    }

    func resume(_ value: T) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(returning: value)
    }
}

nonisolated struct WiFiConnectionDetail: Hashable, Sendable {
    let ssid: String
    let bssid: String?
    let rssi: Int
    let bars: Double
    let channelNumber: Int?
    let band: String?
}

nonisolated struct NetworkServiceInfo: Hashable, Sendable {
    let ipAddress: String
    let subnetMask: String
    let gateway: String
    let dns: [String]
}
