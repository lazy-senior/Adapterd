//
//  AdapterListView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI

struct WifiListView: View {
    var ssids: [String]
    var isLoading: Bool
    @Binding var selectedSSID: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Netzwerke")
                .font(.caption)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
            
            if isLoading && ssids.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .controlSize(.small)
                    Spacer()
                }
                .padding(.vertical, 8)
            } else {
                ScrollView{
                    ForEach(ssids.filter { ssid in ssid != "Prometheus" }, id: \.self) { ssid in
                        AdapterRowView(adapter: ssid, isSelected: ssid == selectedSSID, onSelect: { selectedSSID = ssid })
                    }
                }.frame(height: 340)
            }
        }
    }
}

#Preview {
    let ssids: [String] = ["ssid1", "ssid2"]
    @State var selectedSSID: String = "ssid1"
    WifiListView(
        ssids: ssids,
        isLoading: false,
        selectedSSID: $selectedSSID
    )
}
