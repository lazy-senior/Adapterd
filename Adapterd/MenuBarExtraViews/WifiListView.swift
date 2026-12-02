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
    /// Already in display order.
    var networks: [CWNetwork]
    var isLoading: Bool
    var selectedNetwork: String
    var onSelectNetwork: (CWNetwork) -> Void
    var scrollHeight: CGFloat

    var body: some View {
        SelectableListSection(
            title: title,
            items: networks,
            isLoading: isLoading,
            scrollHeight: scrollHeight
        ) { network in
            if let ssid = network.ssid {
                WifiRowView(
                    network: network,
                    isSelected: ssid == selectedNetwork,
                    onSelect: {
                        onSelectNetwork(network)
                    }
                )
            }
        }
    }
}

#Preview {

}
