//
//  WifiListView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI
import CoreWLAN

struct WifiListView: View {
    var title: String
    var networks: Set<CWNetwork>
    var isLoading: Bool
    @Binding var selectedSSID: String

    var body: some View {
        SelectableListSection(
            title: title,
            items: Array(networks),
            isLoading: isLoading,
            scrollHeight: 72
        ) { network in
            if let ssid = network.ssid {
                WifiRowView(
                    network: network,
                    isSelected: ssid == selectedSSID,
                    onSelect: { selectedSSID = ssid }
                )
            }
        }
    }
}

#Preview {

}
