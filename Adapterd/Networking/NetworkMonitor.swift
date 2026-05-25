//
//  NetworkMonitor.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import Foundation
import CoreWLAN

internal import Combine

@MainActor
class NetworkMonitor: ObservableObject{
    
    @Published var networkAdapters: [NetworkInterfaceInfo] = []
    @Published var seenWifiNetworks: Set<CWNetwork> = []
    @Published var connectedWifi: String = ""
    @Published var isLoading = false
    
    private var timer: Timer?
    
    func start() async {
        await refresh()
        
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            Task { @MainActor in
                await self.refresh()
            }
        }
    }
    
    func stop() {
        timer?.invalidate()
        timer = nil
    }
    
    func refresh() async {
        let shouldShowLoading = networkAdapters.isEmpty && seenWifiNetworks.isEmpty
        if shouldShowLoading {
            isLoading = true
        }
        
        let adapters = await Task.detached {
            await NetworkManager.getNetworkInterfaces()
        }.value
        
        let networks = await Task.detached{
            await NetworkManager.visibleWiFiNetworks()
        }.value
        
        
        await MainActor.run {
            self.networkAdapters = adapters
            self.seenWifiNetworks = networks
            self.connectedWifi = NetworkManager.currentWiFiInfo()?.ssid ?? ""
            self.isLoading = false
        }
        
    }

}
