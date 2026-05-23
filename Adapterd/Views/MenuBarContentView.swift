//
//  MenuBarContentView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import SwiftUI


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
                .padding(.vertical, 8)
            
            WifiToggleView(enabled: $wifiEnabled)
                .padding(.horizontal, 8)
            
            Divider()
                .padding(.vertical, 8)
            
            AdapterListView(
                adapters: monitor.networkAdapters,
                isLoading: monitor.isLoading,
                selectedAdapter: $selectedAdapter
            )
            
            Divider()
                .padding(.vertical,8)
            
            WifiListView(
                networks: monitor.seenWifiNetworks,
                isLoading: monitor.isLoading,
                selectedSSID: $selectedWifi
            )
            
        }
        .listStyle(.inset)
        .padding(8)
        .frame(width: 320)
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
