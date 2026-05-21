//
//  NetworkMonitor.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import Foundation

internal import Combine

@MainActor
class NetworkMonitor: ObservableObject{
    
    @Published var networkAdapters: [String] = []
    @Published var seenWifiNetworks: [String] = []
    
    private var timer: Timer?
    
    func start() {
        refresh()
        
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
            Task { @MainActor in
                self.refresh()
            }
        }
    }
    
    func stop() {
        timer?.invalidate()
        timer = nil
    }
    
    func refresh() {
        let newAdapters = NetworkManager.getAdapters()
        let wifiNetworks = NetworkManager.visibleWiFiNetworks()
        
        if networkAdapters != newAdapters {
            networkAdapters = newAdapters
        }
        
        if seenWifiNetworks != wifiNetworks {
            seenWifiNetworks = wifiNetworks
        }
        
    }
}
