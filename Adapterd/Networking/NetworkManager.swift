//
//  NetworkManager.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import Foundation

class NetworkManager{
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
}
