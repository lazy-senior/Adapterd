//
//  AdapterListView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI

struct AdapterListView: View {
    var adapters: [String]
    var isLoading: Bool
    @Binding var selectedAdapter: String

    var body: some View {
        SelectableListSection(
            title: "Adapter",
            items: adapters,
            isLoading: isLoading
        ) { adapter in
            AdapterRowView(
                adapter: adapter,
                isSelected: adapter == selectedAdapter,
                onSelect: { selectedAdapter = adapter }
            )
        }
    }
}

#Preview {
    let adapters: [String] = ["wlan0", "wlan1"]
    @State var selectedAdapter: String = "wlan0"
    AdapterListView(
        adapters: adapters,
        isLoading: false,
        selectedAdapter: $selectedAdapter
    )
}
