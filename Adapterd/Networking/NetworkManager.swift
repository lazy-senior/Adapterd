//
//  NetworkManager.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import Foundation
import CoreLocation
import CoreWLAN
import SystemConfiguration
import Network

class NetworkManager{
    private static let locationManager = CLLocationManager()
    
    @MainActor
    static func requestLocationAuthorizationIfNeeded() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            print("Location access is required to read Wi-Fi network names")
        default:
            break
        }
    }
    
    static func getNetworkInterfaces() -> [NetworkInterfaceInfo] {
        let interfaces = SCNetworkInterfaceCopyAll() as! [SCNetworkInterface]

        return interfaces.compactMap { interface in
            NetworkInterfaceInfo(interface: interface)
        }
    }
    
    static func getAdapters() -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        process.arguments = ["-listallnetworkservices"]
        
        let pipe = Pipe()
        process.standardOutput = pipe
        
        do {
            try process.run()
            process.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            
            if let output = String(data: data, encoding: .utf8) {
                return output
                    .split(separator: "\n")
                    .dropFirst(1)
                    .map(String.init)
                    .filter{ !$0.hasPrefix("*")}
            }
            
            return []
            
        } catch {
            print(error.localizedDescription)
            return [error.localizedDescription]
        }
    }
    
    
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
    
    static func knownWiFiNetworks() -> [CWNetworkProfile] {
        guard let interface = CWWiFiClient.shared().interface(),
              let configuration = interface.configuration() else {
            return []
        }

        return configuration.networkProfiles.array as! [CWNetworkProfile]
    }
    
    static func currentWiFiInfo() -> (ssid: String, bssid: String?, rssi: Int, channel: CWChannel?)? {
        guard let interface = CWWiFiClient.shared().interface(),
              let ssid = interface.ssid() else {
            return nil
        }

        return (
            ssid: ssid,
            bssid: interface.bssid(),
            rssi: interface.rssiValue(),
            channel: interface.wlanChannel()
        )
    }
    static func connect(to network: CWNetwork, password: String? = nil) async throws {
        guard let interface = CWWiFiClient.shared().interface() else {
            throw NSError(
                domain: "NetworkManager",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "No Wi-Fi interface available"]
            )
        }

        try interface.associate(to: network, password: password)
    }

    static func currentWiFiDetail() -> WiFiConnectionDetail? {
        guard let interface = CWWiFiClient.shared().interface(),
              let ssid = interface.ssid(), !ssid.isEmpty else {
            return nil
        }

        return WiFiConnectionDetail(
            ssid: ssid,
            bssid: interface.bssid(),
            rssi: interface.rssiValue(),
            bars: signalBars(for: interface.rssiValue()),
            channel: interface.wlanChannel(),
            band: bandText(channel: interface.wlanChannel())
        )
    }

    static func wifiServiceName() -> String? {
        getAdapters().first { service in
            let lower = service.lowercased()
            return lower.contains("wifi") || lower.contains("wlan")
        }
    }

    static func networkInfo(service: String) -> NetworkServiceInfo? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        process.arguments = ["-getinfo", service]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else { return nil }
            return parseNetworkInfo(output)
        } catch {
            return nil
        }
    }

    private static func parseNetworkInfo(_ output: String) -> NetworkServiceInfo {
        func line(_ prefix: String) -> String? {
            output.split(separator: "\n")
                .first { $0.hasPrefix(prefix) }
                .map { String($0.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces) }
        }

        let dns = (line("DNS servers") ?? line("DNS")).flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } } ?? []

        return NetworkServiceInfo(
            ipAddress: line("IP address") ?? "",
            subnetMask: line("Subnet mask") ?? "",
            gateway: line("Gateway") ?? "",
            dns: dns
        )
    }

    static func latencyMillis(to host: String, port: UInt16 = 443) -> Int? {
        let start = Date()
        let connection = NWConnection(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
        let semaphore = DispatchSemaphore(value: 0)
        final class Box: @unchecked Sendable { var value: Int? = nil }
        let box = Box()
        connection.stateUpdateHandler = { state in
            if state == .ready, box.value == nil {
                box.value = Int(Date().timeIntervalSince(start) * 1000)
                semaphore.signal()
            }
        }
        connection.start(queue: .global())
        _ = semaphore.wait(timeout: .now() + 3)
        connection.cancel()
        return box.value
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

    private static func bandText(channel: CWChannel?) -> String {
        switch channel?.channelBand {
        case .band6GHz:
            return "6 GHz"
        case .band5GHz:
            return "5 GHz"
        case .band2GHz:
            return "2 GHz"
        default:
            return Loc.Row.unknownBand
        }
    }
}

struct WiFiConnectionDetail: Hashable {
    let ssid: String
    let bssid: String?
    let rssi: Int
    let bars: Double
    let channel: CWChannel?
    let band: String
}

struct NetworkServiceInfo: Hashable {
    let ipAddress: String
    let subnetMask: String
    let gateway: String
    let dns: [String]
}
