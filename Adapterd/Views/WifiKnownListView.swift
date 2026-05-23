//
//  AdapterListView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI
import CoreWLAN

struct WifiKnownListView: View {
    var networks: [CWNetworkProfile]
    var isLoading: Bool
    @Binding var selectedSSID: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Bekannte Netzwerke")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
            
            if isLoading && networks.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .controlSize(.small)
                    Spacer()
                }
                .padding(.vertical, 8)
            } else {
                ScrollView(){
                    VStack(spacing:0){
                        ForEach(Array(networks), id: \.self) { network in
                            if let ssid = network.ssid {
                                WifiKnwonRowView(
                                    network: network,
                                    isSelected: ssid == selectedSSID,
                                    onSelect: { selectedSSID = ssid }
                                )
                            }
                        }
                    }
                }.frame(height: 72)
            }
        }
    }
}

#Preview {

}
