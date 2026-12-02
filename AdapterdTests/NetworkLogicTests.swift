//
//  NetworkLogicTests.swift
//  AdapterdTests
//

import Foundation
import Testing
@testable import Adapterd

struct SignalStrengthTests {
    @Test(arguments: [
        (-40, 1.0), (-60, 1.0),
        (-61, 0.66), (-75, 0.66),
        (-76, 0.33), (-95, 0.33),
    ])
    func bars(rssi: Int, expected: Double) {
        #expect(SignalStrength.bars(forRSSI: rssi) == expected)
    }

    @Test func weakThresholdMatchesBars() {
        #expect(SignalStrength.isWeak(rssi: -76))
        #expect(!SignalStrength.isWeak(rssi: -75))
    }
}

struct WiFiBandTests {
    @Test func ordering() {
        #expect(WiFiBand.unknown < .ghz2_4)
        #expect(WiFiBand.ghz2_4 < .ghz5)
        #expect(WiFiBand.ghz5 < .ghz6)
    }

    @Test func labels() {
        #expect(WiFiBand.ghz2_4.label == "2.4 GHz")
        #expect(WiFiBand.ghz5.label == "5 GHz")
        #expect(WiFiBand.ghz6.label == "6 GHz")
        #expect(WiFiBand.unknown.label == nil)
    }
}

struct NetworkSelectionTests {
    private func entry(_ ssid: String, _ band: WiFiBand, _ rssi: Int) -> ScanEntry {
        ScanEntry(ssid: ssid, band: band, rssi: rssi)
    }

    @Test func higherBandWinsOverStrongerSignal() {
        let slow = entry("Home", .ghz2_4, -40)
        let fast = entry("Home", .ghz5, -70)
        #expect(fast.isPreferred(over: slow))
        #expect(!slow.isPreferred(over: fast))
    }

    @Test func strongerSignalWinsWithinSameBand() {
        #expect(entry("Home", .ghz5, -50).isPreferred(over: entry("Home", .ghz5, -60)))
    }

    @Test func bestPerSSIDKeepsOnePreferredEntryEach() {
        let input = [
            entry("Home", .ghz2_4, -40),
            entry("Home", .ghz5, -65),
            entry("Home", .ghz5, -55),
            entry("Cafe", .ghz2_4, -80),
        ]

        let result = NetworkSelection.bestPerSSID(input) { $0 }

        #expect(result.count == 2)
        #expect(result.contains(entry("Home", .ghz5, -55)))
        #expect(result.contains(entry("Cafe", .ghz2_4, -80)))
    }

    @Test func bestPerSSIDDropsHiddenNetworks() {
        let input = [entry("", .ghz5, -40), entry("Visible", .ghz5, -60)]
        let result = NetworkSelection.bestPerSSID(input) { $0 }
        #expect(result == [entry("Visible", .ghz5, -60)])
    }

    @Test func displayOrderPutsConnectedFirstThenSignalThenName() {
        let input = [
            entry("beta", .ghz5, -70),
            entry("Alpha", .ghz5, -70),
            entry("Strong", .ghz5, -40),
            entry("Mine", .ghz5, -80),
        ]

        let ordered = NetworkSelection.displayOrder(input, connectedSSID: "Mine") { $0 }

        #expect(ordered.map(\.ssid) == ["Mine", "Strong", "Alpha", "beta"])
    }
}

struct PersonalHotspotTests {
    private let ssidElement: [UInt8] = [0x00, 0x04] + Array("Home".utf8)
    private let wpsElement: [UInt8] = [0xDD, 0x05, 0x00, 0x50, 0xF2, 0x04, 0x10]
    private let hotspotElement: [UInt8] = [0xDD, 0x0A, 0x00, 0x17, 0xF2, 0x06, 0x01, 0x01, 0x03, 0x01, 0x00, 0x00]

    @Test func detectsAppleHotspotElement() {
        let data = Data(ssidElement + wpsElement + hotspotElement)
        #expect(PersonalHotspot.isAdvertised(inInformationElements: data))
    }

    @Test func ignoresRegularRouter() {
        #expect(!PersonalHotspot.isAdvertised(inInformationElements: Data(ssidElement + wpsElement)))
    }

    @Test func ignoresOtherAppleElementTypes() {
        let otherApple: [UInt8] = [0xDD, 0x05, 0x00, 0x17, 0xF2, 0x0A, 0x00]
        #expect(!PersonalHotspot.isAdvertised(inInformationElements: Data(ssidElement + otherApple)))
    }

    @Test func toleratesTruncatedData() {
        let truncated = Array(hotspotElement.prefix(4)) // length byte claims more than is there
        #expect(!PersonalHotspot.isAdvertised(inInformationElements: Data(ssidElement + truncated)))
        #expect(!PersonalHotspot.isAdvertised(inInformationElements: Data()))
    }
}

struct GatewayAddressTests {
    @Test(arguments: ["192.0.0.0", "192.0.0.1", "192.0.0.7"])
    func clatPlaceholders(ip: String) {
        #expect(GatewayAddress.isCLATPlaceholder(ip))
    }

    @Test(arguments: ["192.0.0.8", "192.168.178.1", "10.0.0.1", "", "fe80::1", "192.0.0"])
    func realOrInvalidAddresses(ip: String) {
        #expect(!GatewayAddress.isCLATPlaceholder(ip))
    }

    @Test func regularNetworkProbesIPv4AndScopedIPv6() {
        let targets = GatewayAddress.probeTargets(
            ipv4Router: "192.168.178.1", ipv6Router: "fe80::1", interface: "en0")
        #expect(targets == ["192.168.178.1", "fe80::1%en0"])
    }

    @Test func ipv6OnlyHotspotSkipsPlaceholder() {
        // Values seen on an iPhone hotspot over an IPv6-only mobile network.
        let targets = GatewayAddress.probeTargets(
            ipv4Router: "192.0.0.1", ipv6Router: "fe80::b067:b5ff:fe8d:1864", interface: "en0")
        #expect(targets == ["fe80::b067:b5ff:fe8d:1864%en0"])
    }

    @Test func globalIPv6RouterIsNotScoped() {
        let targets = GatewayAddress.probeTargets(ipv4Router: "", ipv6Router: "2001:db8::1", interface: "en0")
        #expect(targets == ["2001:db8::1"])
    }
}

struct AdapterCategoryTests {
    // Values as reported by SCNetworkInterfaceCopyAll() on a MacBook Pro.
    @Test(arguments: [
        ("Ethernet", "Ethernet Adapter (en4)", AdapterCategory.ethernet),
        ("Ethernet", "USB 10/100/1000 LAN", .ethernet),
        ("Ethernet", "Thunderbolt 1", .thunderbolt),
        ("Bridge", "Thunderbolt Bridge", .thunderbolt),
        ("Bridge", "Thunderbolt-Bridge", .thunderbolt),
        ("IEEE80211", "Wi-Fi", .other),
        ("Bridge", "Some Bridge", .other),
    ])
    func category(type: String, name: String, expected: AdapterCategory) {
        #expect(AdapterCategory(interfaceType: type, displayName: name) == expected)
    }
}

struct WeakSignalDetectorTests {
    /// Feeds the samples in order and returns which ones triggered a notification.
    private func notifications(_ samples: [Int?], detector: inout WeakSignalDetector) -> [Bool] {
        samples.map { detector.update(rssi: $0) }
    }

    @Test func notifiesOnceAfterRequiredWeakSamples() {
        var detector = WeakSignalDetector()
        let fired = notifications([-80, -80, -82], detector: &detector)
        #expect(fired == [false, true, false])
        #expect(detector.isWeak)
    }

    @Test func hoveringAroundThresholdDoesNotRenotify() {
        var detector = WeakSignalDetector()
        // Weak, then back above -75 but below the -70 recovery level, then weak again.
        let fired = notifications([-80, -80, -73, -80, -80], detector: &detector)
        #expect(fired == [false, true, false, false, false])
        #expect(detector.isWeak)
    }

    @Test func notifiesAgainAfterRealRecovery() {
        var detector = WeakSignalDetector()
        let fired = notifications([-80, -80, -60, -80, -80], detector: &detector)
        #expect(fired == [false, true, false, false, true])
    }

    @Test func singleWeakSampleIsIgnored() {
        var detector = WeakSignalDetector()
        let fired = notifications([-80, -60, -80], detector: &detector)
        #expect(fired == [false, false, false])
        #expect(!detector.isWeak)
    }

    @Test func disconnectResetsState() {
        var detector = WeakSignalDetector()
        _ = notifications([-80, -80, nil], detector: &detector)
        #expect(!detector.isWeak)
    }
}

struct ConnectionEventsTests {
    @Test func notifiesOnRealDisconnect() {
        #expect(ConnectionEvents.shouldNotifyDisconnect(
            previousSSID: "Home", currentSSID: nil, isPoweredOn: true, canReadSSID: true))
    }

    @Test func silentWhenWiFiSwitchedOff() {
        #expect(!ConnectionEvents.shouldNotifyDisconnect(
            previousSSID: "Home", currentSSID: nil, isPoweredOn: false, canReadSSID: true))
    }

    @Test func silentWhenLocationAccessMissing() {
        #expect(!ConnectionEvents.shouldNotifyDisconnect(
            previousSSID: "Home", currentSSID: nil, isPoweredOn: true, canReadSSID: false))
    }

    @Test func silentWhenStillConnectedOrNeverConnected() {
        #expect(!ConnectionEvents.shouldNotifyDisconnect(
            previousSSID: "Home", currentSSID: "Other", isPoweredOn: true, canReadSSID: true))
        #expect(!ConnectionEvents.shouldNotifyDisconnect(
            previousSSID: nil, currentSSID: nil, isPoweredOn: true, canReadSSID: true))
    }
}
