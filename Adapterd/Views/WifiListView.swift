//
//  AdapterListView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI
import CoreWLAN

struct WifiListView: View {
    var networks: Set<CWNetwork>
    var isLoading: Bool
    @Binding var selectedSSID: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Netzwerke")
                .font(.caption)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
            
            if isLoading && networks.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .controlSize(.small)
                    Spacer()
                }
                .padding(.vertical, 8)
            } else {
                ScrollView{
                    ForEach(Array(networks), id: \.self) { network in
                        if let ssid = network.ssid {
                            WifiRowView(
                                network: network,
                                isSelected: ssid == selectedSSID,
                                onSelect: { selectedSSID = ssid }
                            )
                        }
                    }
                }.frame(height: 340)
            }
        }
    }
}

#Preview {

}
