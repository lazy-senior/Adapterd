//
//  MenuBarContentView.swift
//  Adapterd
//

import SwiftUI
import CoreWLAN
import Charts

struct MenuBarContentView: View {
    @ObservedObject var monitor: NetworkMonitor
    @ObservedObject var location: LocationPermission

    @State private var selection: String = "wifi"
    @State private var selectedAdapter: NetworkInterfaceInfo = NetworkInterfaceInfo()
    @State private var wifiPassword: String = ""
    @State private var pendingWifiNetwork: CWNetwork?
    @State private var wifiConnectionError: String?
    @State private var isConnectingWifi = false
    @State private var showHistory = false
    @FocusState private var isPasswordFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdapterPickerView(selection: $selection)

            Divider()
                .padding(.top, 8)
                .padding(.bottom, 4)

            if selection == "wifi" {
                wifiContent
            } else {
                adapterContent
            }

            Divider()
                .padding(.vertical, 4)

            footer
        }
        .listStyle(.inset)
        .padding(8)
        .frame(width: 320)
        // Scan only while the panel is actually on screen.
        .background(PanelVisibilityObserver { visible in
            monitor.setPanelVisible(visible)
        })
        .animation(.easeInOut(duration: 0.2), value: selection)
        .animation(.easeInOut(duration: 0.2), value: pendingWifiNetwork?.ssid ?? "")
    }

    @ViewBuilder
    private var wifiContent: some View {
        if monitor.isWiFiPoweredOn {
            VStack(alignment: .leading, spacing: 0) {
                Text(Loc.Picker.wifi)
                    .fontWeight(.bold)
                    .padding(.horizontal, 4)

                if !location.isAuthorized {
                    Divider().padding(.vertical, 4)
                    locationHint
                }

                Divider().padding(.vertical, 4)

                if let detail = monitor.wifiDetail {
                    WifiDetailView(
                        detail: detail,
                        isHotspot: monitor.isConnectedToHotspot,
                        gateway: monitor.gatewayInfo,
                        latencyMs: monitor.latencyMs,
                        showHistory: $showHistory
                    )
                    .padding(.horizontal, 4)

                    if showHistory {
                        SignalHistoryChart(samples: monitor.signalHistory)
                            .padding(.horizontal, 4)
                            .padding(.bottom, 4)
                    }
                } else if location.isAuthorized {
                    // Without location access macOS hides the SSID, so we can't
                    // tell "not connected" apart; the hint above explains it.
                    Text(Loc.Detail.notConnected)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 4)
                }

                Divider().padding(.vertical, 4)

                // The lists stay available while disconnected; that is when
                // they are needed most.
                if let network = pendingWifiNetwork {
                    wifiPasswordView(for: network)
                } else {
                    networkLists
                }
            }
            .transition(.opacity)
        } else {
            wifiOffView
        }
    }

    @ViewBuilder
    private var networkLists: some View {
        // Like the system Wi-Fi menu, hotspots get their own section on top.
        if !hotspotWifiNetworks.isEmpty {
            WifiListView(
                title: Loc.WiFiTab.personalHotspot,
                networks: hotspotWifiNetworks,
                isLoading: false,
                selectedNetwork: monitor.connectedWifi,
                onSelectNetwork: beginPasswordEntry,
                scrollHeight: 72
            )

            Divider()
                .padding(.vertical, 4)
        }

        WifiListView(
            title: Loc.WiFiTab.knownNetworks,
            networks: knownSeenWifiNetworks,
            isLoading: monitor.isLoading,
            selectedNetwork: monitor.connectedWifi,
            onSelectNetwork: beginPasswordEntry,
            scrollHeight: 72
        )

        Divider()
            .padding(.vertical, 4)

        WifiListView(
            title: Loc.WiFiTab.networks,
            networks: otherSeenWifiNetworks,
            isLoading: monitor.isLoading,
            selectedNetwork: monitor.connectedWifi,
            onSelectNetwork: beginPasswordEntry,
            scrollHeight: 108
        )

        Divider()
            .padding(.vertical, 4)

        Link(Loc.WiFiTab.settingsLink, destination: Self.wifiSettingsURL)
            .padding(.horizontal, 4)
            .buttonStyle(.borderless)
    }

    private static let wifiSettingsURL = URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension")!

    private var locationHint: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(Loc.Location.hint, systemImage: "location.slash")
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)

            if location.canRequest {
                Button(Loc.Location.allow) {
                    location.requestIfNeeded()
                }
            } else {
                Link(Loc.Location.openSettings, destination: LocationPermission.privacySettingsURL)
                    .font(.footnote)
            }
        }
        .padding(.horizontal, 4)
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button(Loc.App.quit) {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 4)
    }

    private var wifiOffView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Loc.WiFiOff.title)
                .fontWeight(.semibold)
            Text(Loc.WiFiOff.hint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Link(Loc.WiFiTab.settingsLink, destination: Self.wifiSettingsURL)
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private var adapterContent: some View {
        ForEach(Array(AdapterCategory.allCases.enumerated()), id: \.offset) { index, category in
            if index > 0 {
                Divider()
                    .padding(.vertical, 4)
            }
            AdapterListView(
                title: title(for: category),
                adapters: monitor.networkAdapters.filter { $0.category == category },
                isLoading: monitor.isLoading,
                selectedAdapter: $selectedAdapter
            )
        }
    }

    private func title(for category: AdapterCategory) -> String {
        switch category {
        case .ethernet: return Loc.Adapters.ethernet
        case .thunderbolt: return Loc.Adapters.thunderbolt
        case .other: return Loc.Adapters.other
        }
    }

    /// Personal Hotspots (iPhone/iPad) in range.
    private var hotspotWifiNetworks: [CWNetwork] {
        sortedForDisplay(monitor.seenWifiNetworks.filter(\.isPersonalHotspot))
    }

    /// Known networks in range, connected one first, then by signal.
    private var knownSeenWifiNetworks: [CWNetwork] {
        sortedForDisplay(monitor.seenWifiNetworks.filter { !$0.isPersonalHotspot && isKnown($0) })
    }

    /// Everything else in range (no network is listed twice).
    private var otherSeenWifiNetworks: [CWNetwork] {
        sortedForDisplay(monitor.seenWifiNetworks.filter { !$0.isPersonalHotspot && !isKnown($0) })
    }

    private func isKnown(_ network: CWNetwork) -> Bool {
        network.ssid.map(monitor.knownSSIDs.contains) ?? false
    }

    private func sortedForDisplay(_ networks: Set<CWNetwork>) -> [CWNetwork] {
        NetworkSelection.displayOrder(networks, connectedSSID: monitor.wifiDetail?.ssid) { $0.scanEntry }
    }

    private func isOpen(_ network: CWNetwork) -> Bool {
        network.supportsSecurity(.none)
    }

    private func wifiPasswordView(for network: CWNetwork) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            WifiRowView(
                network: network,
                isSelected: false,
                iconStyle: .password,
                onSelect: { }
            )

            if !isOpen(network) {
                SecureField(Loc.Connect.passwordPlaceholder, text: $wifiPassword)
                    .textFieldStyle(.roundedBorder)
                    .focused($isPasswordFocused)
                    .disabled(isConnectingWifi)
            }

            if let wifiConnectionError {
                Text(wifiConnectionError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                Button(Loc.Connect.cancel) {
                    cancelPasswordEntry()
                }
                .disabled(isConnectingWifi)

                Spacer()

                Button {
                    connect(to: network)
                } label: {
                    if isConnectingWifi {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text(Loc.Connect.connect)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isConnectingWifi)
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 4)
        .onAppear {
            isPasswordFocused = true
        }
    }

    private func beginPasswordEntry(for network: CWNetwork) {
        guard let ssid = network.ssid, ssid != monitor.connectedWifi else { return }
        pendingWifiNetwork = network
        wifiPassword = ""
        wifiConnectionError = nil
    }

    private func cancelPasswordEntry() {
        pendingWifiNetwork = nil
        wifiPassword = ""
        wifiConnectionError = nil
        isConnectingWifi = false
    }

    private func connect(to network: CWNetwork) {
        guard let ssid = network.ssid else { return }
        let password = wifiPassword.isEmpty ? nil : wifiPassword
        isConnectingWifi = true
        wifiConnectionError = nil

        Task {
            do {
                try await NetworkManager.connect(toSSID: ssid, password: password)
                cancelPasswordEntry()
                await monitor.refresh(full: true)
            } catch {
                wifiConnectionError = error.localizedDescription
                isConnectingWifi = false
            }
        }
    }
}

struct WifiDetailView: View {
    let detail: WiFiConnectionDetail
    let isHotspot: Bool
    let gateway: NetworkServiceInfo?
    let latencyMs: Int?
    @Binding var showHistory: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: isHotspot ? "personalhotspot" : (detail.bars > 0.33 ? "wifi" : "wifi.exclamationmark"))
                Text(detail.ssid)
                    .fontWeight(.semibold)
                Spacer()
                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(detail.ssid, forType: .string)
                }) {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)

                Button(action: {
                    showHistory = !showHistory
                }) {
                    Image(systemName: showHistory ? "chart.line.down.xaxis.base" : "chart.line.up.xaxis.base")
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Text("\(detail.rssi) dBm")
                    .font(.caption)
                    .monospacedDigit()
                if let channel = detail.channelNumber {
                    Text("\(Loc.Detail.channel) \(channel)")
                        .font(.caption)
                        .monospacedDigit()
                }
                Text(detail.band ?? Loc.Row.unknownBand)
                    .font(.caption)
                    .monospacedDigit()
                Spacer()
                if let gateway, !gateway.displayGateway.isEmpty {
                    Text("\(Loc.Detail.gateway): \(gateway.displayGateway)")
                        .font(.caption)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                if let latencyMs {
                    Text("\(Loc.Detail.latency): \(latencyMs) ms")
                        .font(.caption)
                        .monospacedDigit()
                }
            }
            .foregroundStyle(.secondary)
        }
    }
}

struct SignalHistoryChart: View {
    let samples: [SignalSample]

    var body: some View {
        Chart(samples) { sample in
            LineMark(
                x: .value(Loc.Detail.time, sample.timestamp),
                y: .value("RSSI", sample.rssi)
            )
            .interpolationMethod(.catmullRom)
            AreaMark(
                x: .value(Loc.Detail.time, sample.timestamp),
                y: .value("RSSI", sample.rssi)
            )
            .interpolationMethod(.catmullRom)
            .foregroundStyle(.linearGradient(
                colors: [.accentColor.opacity(0.3), .accentColor.opacity(0.05)],
                startPoint: .top,
                endPoint: .bottom
            ))
        }
        .frame(height: 100)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(0.06))
        )
    }
}

#Preview {
}
