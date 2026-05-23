//
//  NetworkManager.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import Foundation
import CoreLocation
import CoreWLAN

class NetworkManager{
    private static let locationManager = CLLocationManager()
    
    @MainActor
    static func requestLocationAuthorizationIfNeeded() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            print("Location access is required to read Wi-Fi network names")
        default:
            break
        }
    }
    
    static func getAdapters() -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        process.arguments = ["-listallnetworkservices"]
        
        let pipe = Pipe()
        process.standardOutput = pipe
        
        do {
            try process.run()
            process.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            
            if let output = String(data: data, encoding: .utf8) {
                return output
                    .split(separator: "\n")
                    .dropFirst(1)
                    .map(String.init)
                    .filter{ !$0.hasPrefix("*")}
            }
            
            return []
            
        } catch {
            print(error.localizedDescription)
            return [error.localizedDescription]
        }
    }
    
    
    static func visibleWiFiNetworks() -> [String] {
        guard let interface = CWWiFiClient.shared().interface() else {
            print("No default Wi-Fi interface available")
            return []
        }
        
        do {
            let networks = try interface.scanForNetworks(withName: nil)
            let networkNames = networks
                .compactMap(\.ssid)
                .sorted()
            
            print("Wi-Fi scan found \(networks.count) networks, \(networkNames.count) named")
            networkNames.forEach { print("- \($0)") }
            
            return networkNames
        } catch {
            print("Wi-Fi scan failed:", error)
            return []
        }
    }
}
