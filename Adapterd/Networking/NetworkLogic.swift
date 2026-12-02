//
//  NetworkLogic.swift
//  Adapterd
//
//  Pure decision logic, kept free of CoreWLAN/SystemConfiguration calls so it
//  can be unit tested. The thin adapters for CoreWLAN types live at the bottom.
//

import Foundation
import CoreWLAN

// MARK: - Band

/// Wi-Fi frequency band, ordered by preference (6 GHz is best).
nonisolated enum WiFiBand: Int, Comparable, Sendable {
    case unknown = 0
    case ghz2_4
    case ghz5
    case ghz6

    /// Display label, or `nil` when the band is unknown (the view localizes that case).
    var label: String? {
        switch self {
        case .ghz2_4: return "2.4 GHz"
        case .ghz5: return "5 GHz"
        case .ghz6: return "6 GHz"
        case .unknown: return nil
        }
    }

    static func < (lhs: WiFiBand, rhs: WiFiBand) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

// MARK: - Signal strength

nonisolated enum SignalStrength {
    /// At or above this RSSI the signal counts as strong.
    static let strongRSSI = -60
    /// Below this RSSI the signal counts as weak.
    static let weakRSSI = -75

    /// Fill level for the variable-value `wifi` SF Symbol (0.33 / 0.66 / 1.0).
    static func bars(forRSSI rssi: Int) -> Double {
        if rssi >= strongRSSI { return 1.0 }
        if rssi >= weakRSSI { return 0.66 }
        return 0.33
    }

    static func isWeak(rssi: Int) -> Bool {
        rssi < weakRSSI
    }
}

// MARK: - Network selection and ordering

/// The parts of a scan result that decide which entry wins and how it is sorted.
nonisolated struct ScanEntry: Equatable, Sendable {
    let ssid: String
    let band: WiFiBand
    let rssi: Int
    var isPersonalHotspot = false

    /// Higher band wins; within the same band the stronger signal wins.
    func isPreferred(over other: ScanEntry) -> Bool {
        if band != other.band {
            return band > other.band
        }
        return rssi > other.rssi
    }
}

nonisolated enum NetworkSelection {
    /// Keeps one entry per SSID (the preferred access point) and drops hidden
    /// networks, i.e. those `entry` maps to `nil` or to an empty SSID.
    static func bestPerSSID<T>(_ items: some Sequence<T>, entry: (T) -> ScanEntry?) -> [T] {
        var best: [String: (item: T, entry: ScanEntry)] = [:]

        for item in items {
            guard let candidate = entry(item), !candidate.ssid.isEmpty else { continue }
            if let current = best[candidate.ssid], !candidate.isPreferred(over: current.entry) {
                continue
            }
            best[candidate.ssid] = (item, candidate)
        }

        return best.values.map(\.item)
    }

    /// Display order: the connected network first, then strongest signal, then name.
    static func displayOrder<T>(
        _ items: some Sequence<T>,
        connectedSSID: String?,
        entry: (T) -> ScanEntry?
    ) -> [T] {
        items
            .compactMap { item in entry(item).map { (item, $0) } }
            .sorted { lhs, rhs in
                let lhsConnected = lhs.1.ssid == connectedSSID
                let rhsConnected = rhs.1.ssid == connectedSSID
                if lhsConnected != rhsConnected { return lhsConnected }
                if lhs.1.rssi != rhs.1.rssi { return lhs.1.rssi > rhs.1.rssi }
                return lhs.1.ssid.localizedStandardCompare(rhs.1.ssid) == .orderedAscending
            }
            .map(\.0)
    }
}

// MARK: - Personal Hotspot

nonisolated enum PersonalHotspot {
    /// iPhone/iPad Personal Hotspots advertise themselves with an Apple
    /// vendor-specific element in their beacon: tag 221, OUI 00:17:F2, type 0x06
    /// (e.g. `DD 0A 00 17 F2 06 01 01 03 01 00 00`). Not documented by Apple;
    /// this is the signature observed in the wild.
    static func isAdvertised(inInformationElements data: Data) -> Bool {
        let bytes = [UInt8](data)
        var index = 0

        while index + 2 <= bytes.count {
            let id = bytes[index]
            let length = Int(bytes[index + 1])
            let start = index + 2
            let end = start + length
            guard end <= bytes.count else { break }

            if id == 221, length >= 4,
               bytes[start] == 0x00, bytes[start + 1] == 0x17, bytes[start + 2] == 0xF2,
               bytes[start + 3] == 0x06 {
                return true
            }
            index = end
        }
        return false
    }
}

// MARK: - Gateway

nonisolated enum GatewayAddress {
    /// On IPv6-only networks with 464XLAT (common for iPhone hotspots on mobile
    /// data) macOS assigns IPv4 placeholders from 192.0.0.0/29 (RFC 7335), e.g.
    /// router 192.0.0.1. There is no real IPv4 router behind it to measure.
    static func isCLATPlaceholder(_ ipv4: String) -> Bool {
        let parts = ipv4.split(separator: ".").compactMap { UInt8($0) }
        guard parts.count == 4 else { return false }
        return parts[0] == 192 && parts[1] == 0 && parts[2] == 0 && parts[3] < 8
    }

    /// Hosts worth probing for latency, most useful first. Link-local IPv6
    /// routers need the interface as scope (`fe80::1%en0`).
    static func probeTargets(ipv4Router: String, ipv6Router: String, interface: String) -> [String] {
        var targets: [String] = []
        if !ipv4Router.isEmpty, !isCLATPlaceholder(ipv4Router) {
            targets.append(ipv4Router)
        }
        if !ipv6Router.isEmpty {
            let needsScope = ipv6Router.lowercased().hasPrefix("fe80:") && !ipv6Router.contains("%")
            targets.append(needsScope ? "\(ipv6Router)%\(interface)" : ipv6Router)
        }
        return targets
    }
}

// MARK: - Adapter grouping

nonisolated enum AdapterCategory: CaseIterable, Sendable {
    case ethernet
    case thunderbolt
    case other

    /// Groups by SystemConfiguration interface type. Thunderbolt ports report
    /// type "Ethernet" (named "Thunderbolt N") and the Thunderbolt Bridge reports
    /// "Bridge", so the brand name is the only way to tell them apart.
    init(interfaceType: String, displayName: String) {
        let isThunderboltName = displayName.localizedCaseInsensitiveContains("Thunderbolt")

        switch interfaceType {
        case "Ethernet" where isThunderboltName, "Bridge" where isThunderboltName:
            self = .thunderbolt
        case "Ethernet":
            self = .ethernet
        default:
            self = .other
        }
    }
}

// MARK: - Notifications

/// Decides when to send the "weak signal" notification. Uses hysteresis so a
/// signal hovering around the threshold does not notify over and over: the
/// signal must stay weak for `requiredSamples` refreshes, and only counts as
/// recovered once it climbs back to `recoverRSSI`.
nonisolated struct WeakSignalDetector: Sendable {
    var weakRSSI = SignalStrength.weakRSSI
    var recoverRSSI = -70
    var requiredSamples = 2

    private(set) var isWeak = false
    private var weakSamples = 0

    /// Feed the current RSSI (`nil` while disconnected). Returns `true` exactly
    /// once when the signal has just become weak.
    mutating func update(rssi: Int?) -> Bool {
        guard let rssi else {
            isWeak = false
            weakSamples = 0
            return false
        }

        if rssi < weakRSSI {
            weakSamples += 1
            if !isWeak, weakSamples >= requiredSamples {
                isWeak = true
                return true
            }
        } else {
            weakSamples = 0
            if rssi >= recoverRSSI {
                isWeak = false
            }
        }
        return false
    }
}

nonisolated enum ConnectionEvents {
    /// Only report a disconnect when we really lost a connection: Wi-Fi is still
    /// powered on (not switched off on purpose) and we are allowed to read SSIDs
    /// (missing location access also makes the SSID disappear).
    static func shouldNotifyDisconnect(
        previousSSID: String?,
        currentSSID: String?,
        isPoweredOn: Bool,
        canReadSSID: Bool
    ) -> Bool {
        previousSSID != nil && currentSSID == nil && isPoweredOn && canReadSSID
    }
}

// MARK: - CoreWLAN adapters

nonisolated extension WiFiBand {
    init(_ band: CWChannelBand?) {
        switch band {
        case .band2GHz: self = .ghz2_4
        case .band5GHz: self = .ghz5
        case .band6GHz: self = .ghz6
        default: self = .unknown
        }
    }
}

nonisolated extension CWNetwork {
    var scanEntry: ScanEntry? {
        guard let ssid else { return nil }
        return ScanEntry(
            ssid: ssid,
            band: WiFiBand(wlanChannel?.channelBand),
            rssi: rssiValue,
            isPersonalHotspot: isPersonalHotspot
        )
    }

    var isPersonalHotspot: Bool {
        informationElementData.map(PersonalHotspot.isAdvertised(inInformationElements:)) ?? false
    }
}
