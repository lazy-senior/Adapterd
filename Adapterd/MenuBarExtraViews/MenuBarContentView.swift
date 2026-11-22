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
        .animation(.easeInOut(duration: 0.2), value: selection)
        .animation(.easeInOut(duration: 0.2), value: pendingWifiNetwork?.ssid ?? "")
    }

    @ViewBuilder
    private var wifiContent: some View {
        if monitor.isWiFiEnabled {
            VStack(alignment: .leading, spacing: 0) {
                WifiToggleView(enabled: $monitor.isWiFiEnabled)
                    .padding(.horizontal, 4)

                if !location.isAuthorized {
                    Divider().padding(.vertical, 4)
                    locationHint
                }

                Divider().padding(.vertical, 4)

                if let detail = monitor.wifiDetail {
                    WifiDetailView(
                        detail: detail,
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
                } else {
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
            networks: monitor.seenWifiNetworks,
            isLoading: monitor.isLoading,
            selectedNetwork: monitor.connectedWifi,
            onSelectNetwork: beginPasswordEntry,
            scrollHeight: 108
        )

        Divider()
            .padding(.vertical, 4)

        Link(Loc.WiFiTab.settingsLink,
             destination: URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension")!)
            .padding(.horizontal, 4)
        .buttonStyle(.borderless)
        .foregroundColor(.white)
    }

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
            Button(Loc.WiFiOff.reenable) {
                monitor.setWiFiEnabled(true)
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private var adapterContent: some View {
        AdapterListView(
            title: "Ethernet",
            adapters: monitor.networkAdapters.filter { $0.displayName.contains("Ethernet") },
            isLoading: monitor.isLoading,
            selectedAdapter: $selectedAdapter
        )
        Divider()
            .padding(.vertical, 4)
        AdapterListView(
            title: "Thunderbolt",
            adapters: monitor.networkAdapters.filter { $0.displayName.contains("Thunderbolt") },
            isLoading: monitor.isLoading,
            selectedAdapter: $selectedAdapter
        )
        Divider()
            .padding(.vertical, 4)
        AdapterListView(
            title: "Andere Adapter",
            adapters: monitor.networkAdapters.filter { adapter in
                !adapter.displayName.contains("Thunderbolt") && !adapter.displayName.contains("Ethernet")
            },
            isLoading: monitor.isLoading,
            selectedAdapter: $selectedAdapter
        )
    }

    private var knownSeenWifiNetworks: Set<CWNetwork> {
        monitor.seenWifiNetworks.filter { network in
            network.ssid.map(monitor.knownSSIDs.contains) ?? false
        }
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
                await monitor.refresh()
            } catch {
                wifiConnectionError = error.localizedDescription
                isConnectingWifi = false
            }
        }
    }
}

struct WifiDetailView: View {
    let detail: WiFiConnectionDetail
    let gateway: NetworkServiceInfo?
    let latencyMs: Int?
    @Binding var showHistory: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: detail.bars > 0.33 ? "wifi" : "wifi.exclamationmark")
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
                    Text("Kanal \(channel)")
                        .font(.caption)
                        .monospacedDigit()
                }
                Text(detail.band ?? Loc.Row.unknownBand)
                    .font(.caption)
                    .monospacedDigit()
                Spacer()
                if let gateway, !gateway.gateway.isEmpty {
                    Text("\(Loc.Detail.gateway): \(gateway.gateway)")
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
