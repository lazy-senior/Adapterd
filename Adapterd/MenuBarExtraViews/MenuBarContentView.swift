//
//  MenuBarContentView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import SwiftUI
import CoreWLAN


struct MenuBarContentView: View {
    @StateObject private var monitor = NetworkMonitor()
    
    @State private var selectedAdapter: String = ""
    @State private var selection: String = "wifi"
    
    @State private var wifiEnabled: Bool = true
    @State private var pendingWifiNetwork: CWNetwork?
    @State private var wifiPassword: String = ""
    @State private var wifiConnectionError: String?
    @State private var isConnectingWifi = false
    @FocusState private var isPasswordFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdapterPickerView(selection: $selection)

            Divider()
                .padding(.top,8)
                .padding(.bottom, 4)
            
            if selection == "wifi" {
                Group{
                    WifiToggleView(enabled: $wifiEnabled)
                        .padding(.horizontal, 4)
                    
                    Divider()
                        .padding(.vertical, 4)
                    
                    if let pendingWifiNetwork {
                        wifiPasswordView(for: pendingWifiNetwork)
                    } else {
                        WifiListView(
                            title: "Bekannte Netzwerke",
                            networks: knownSeenWifiNetworks,
                            isLoading: monitor.isLoading,
                            selectedNetwork: monitor.connectedWifi,
                            onSelectNetwork: beginPasswordEntry
                        )
                        
                        Divider()
                            .padding(.vertical, 4)
                        
                        WifiListView(
                            title: "Netzwerke",
                            networks: monitor.seenWifiNetworks,
                            isLoading: monitor.isLoading,
                            selectedNetwork: monitor.connectedWifi,
                            onSelectNetwork: beginPasswordEntry
                        )
                    }
                }.transition(.opacity)
            }
            if selection == "ethernet" {
                AdapterListView(
                    adapters: monitor.networkAdapters,
                    isLoading: monitor.isLoading,
                    selectedAdapter: $selectedAdapter
                ).transition(.opacity)
            }
           
            
            
        }
        .listStyle(.inset)
        .padding(8)
        .frame(width: 320)
        .animation(.easeInOut(duration: 0.2), value: selection)
        .animation(.easeInOut(duration: 0.2), value: pendingWifiNetwork?.ssid ?? "")
        .onAppear {
            NetworkManager.requestLocationAuthorizationIfNeeded()
            Task {
                await monitor.start()
            }

            if selectedAdapter.isEmpty {
                selectedAdapter = monitor.networkAdapters.first ?? ""
            }

        }
        .onDisappear {
            monitor.stop()
        }
    }

    private var knownSeenWifiNetworks: Set<CWNetwork> {
        monitor.seenWifiNetworks.filter { network in
            NetworkManager.knownWiFiNetworks().contains { profile in
                profile.ssid == network.ssid
            }
        }
    }

    private func wifiPasswordView(for network: CWNetwork) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            WifiRowView(
                network: network,
                isSelected: false,
                iconStyle: .password,
                onSelect: { }
            )

            SecureField("Passwort", text: $wifiPassword)
                .textFieldStyle(.roundedBorder)
                .focused($isPasswordFocused)
                .disabled(isConnectingWifi)

            if let wifiConnectionError {
                Text(wifiConnectionError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                Button("Abbrechen") {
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
                        Text("Verbinden")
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
        let password = wifiPassword.isEmpty ? nil : wifiPassword
        isConnectingWifi = true
        wifiConnectionError = nil

        Task {
            do {
                try await NetworkManager.connect(to: network, password: password)
                await monitor.refresh()
                pendingWifiNetwork = nil
                wifiPassword = ""
            } catch {
                wifiConnectionError = error.localizedDescription
            }

            isConnectingWifi = false
        }
    }
}

#Preview {
    MenuBarContentView()
}
