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
    @State private var selectedWifi: String = ""
    @State private var selection: String = "wifi"
    
    @State private var wifiEnabled: Bool = true
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdapterPickerView(selection: $selection)

            Divider()
                .padding(.vertical, 4)
            
            if selection == "wifi" {
                Group{
                    WifiToggleView(enabled: $wifiEnabled)
                        .padding(.horizontal, 4)
                    
                    Divider()
                        .padding(.vertical, 4)
                    
                    
                    WifiListView(
                        title: "Bekannte Netzwerke",
                        networks: monitor.seenWifiNetworks.filter { network in
                            NetworkManager.knownWiFiNetworks().contains { profile in
                                profile.ssid == network.ssid
                            }
                        },
                        isLoading: monitor.isLoading,
                        selectedSSID: $selectedWifi
                    )
                    
                    Divider()
                        .padding(.vertical, 4)
                    
                    WifiListView(
                        title: "Netzwerke",
                        networks: monitor.seenWifiNetworks,
                        isLoading: monitor.isLoading,
                        selectedSSID: $selectedWifi
                    )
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

}

#Preview {
    MenuBarContentView()
}
