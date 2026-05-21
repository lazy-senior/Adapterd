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
    
    private var timer: Timer?
    
    func start() {
        print("Starting Network Monitor")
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
        let output = NetworkManager.getAdapters()
        
        let newAdapters = output
        
        newAdapters.forEach { print($0) }
        
        if networkAdapters != newAdapters {
            networkAdapters = newAdapters
        }
        
    }
}
