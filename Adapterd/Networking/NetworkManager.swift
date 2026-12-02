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
            return Set(NetworkSelection.bestPerSSID(networks) { $0.scanEntry })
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

    /// Whether the Wi-Fi radio is switched on (in Control Center / Settings).
    static func isWiFiPoweredOn() -> Bool {
        CWWiFiClient.shared().interface()?.powerOn() ?? false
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
            bars: SignalStrength.bars(forRSSI: rssi),
            channelNumber: channel?.channelNumber,
            band: WiFiBand(channel?.channelBand).label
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
        guard let network = NetworkSelection.bestPerSSID(matches, entry: { $0.scanEntry })
            .first(where: { $0.ssid == ssid }) else {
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
            let ipv6 = SCDynamicStoreCopyValue(store, "\(serviceKey)/IPv6" as CFString) as? [String: Any]
            let serviceDNS = SCDynamicStoreCopyValue(store, "\(serviceKey)/DNS" as CFString) as? [String: Any]
            let globalDNS = SCDynamicStoreCopyValue(store, "State:/Network/Global/DNS" as CFString) as? [String: Any]
            let dns = (serviceDNS?["ServerAddresses"] ?? globalDNS?["ServerAddresses"]) as? [String] ?? []

            return NetworkServiceInfo(
                ipAddress: (ipv4["Addresses"] as? [String])?.first ?? "",
                subnetMask: (ipv4["SubnetMasks"] as? [String])?.first ?? "",
                gateway: ipv4["Router"] as? String ?? "",
                gateway6: ipv6?["Router"] as? String ?? "",
                interfaceName: bsdName,
                dns: dns
            )
        }

        return nil
    }

    // MARK: Latency

    /// Probes the gateway(s) on several common ports in parallel and returns the
    /// first answer. Many routers only listen on some of them, and a firewall may
    /// silently drop the rest.
    @concurrent
    static func gatewayLatencyMillis(to hosts: [String]) async -> Int? {
        await withTaskGroup(of: Int?.self) { group in
            for host in hosts {
                for port: UInt16 in [53, 80, 443] {
                    group.addTask { await latencyMillis(to: host, port: port) }
                }
            }
            for await result in group {
                if let result {
                    group.cancelAll()
                    return result
                }
            }
            return nil
        }
    }

    /// Round-trip time of a TCP handshake to `host:port`, or `nil` on timeout or
    /// error. A refused connection (RST) is a full round trip too, so it counts.
    /// Never blocks a thread while waiting, and stops early when cancelled.
    @concurrent
    static func latencyMillis(
        to host: String,
        port: UInt16,
        timeout: Duration = .seconds(2)
    ) async -> Int? {
        guard let endpointPort = NWEndpoint.Port(rawValue: port) else { return nil }

        let connection = NWConnection(host: NWEndpoint.Host(host), port: endpointPort, using: .tcp)
        let queue = DispatchQueue(label: "Adapterd.latency")
        let start = ContinuousClock.now

        let result: Int? = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let resumer = ResumeOnce(continuation)
                let elapsedMillis = { Int((ContinuousClock.now - start) / .milliseconds(1)) }

                connection.stateUpdateHandler = { state in
                    switch state {
                    case .ready:
                        resumer.resume(elapsedMillis())
                    case .waiting(let error), .failed(let error):
                        if case .posix(.ECONNREFUSED) = error {
                            resumer.resume(elapsedMillis())
                        } else {
                            resumer.resume(nil)
                        }
                    case .cancelled:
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
        } onCancel: {
            connection.cancel()
        }

        connection.cancel()
        return result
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
    /// IPv4 router (may be a CLAT placeholder on IPv6-only networks).
    let gateway: String
    /// IPv6 router, usually link-local (`fe80::…`).
    let gateway6: String
    let interfaceName: String
    let dns: [String]

    /// The router to show: IPv4 unless it is only a CLAT placeholder.
    var displayGateway: String {
        if !gateway.isEmpty, !GatewayAddress.isCLATPlaceholder(gateway) {
            return gateway
        }
        return gateway6.isEmpty ? gateway : gateway6
    }

    var latencyTargets: [String] {
        GatewayAddress.probeTargets(ipv4Router: gateway, ipv6Router: gateway6, interface: interfaceName)
    }
}
