//
//  AdapterListView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI

struct AdapterListView: View {
    var title: String
    var adapters: [NetworkInterfaceInfo]
    var isLoading: Bool
    @Binding var selectedAdapter: NetworkInterfaceInfo

    var body: some View {
        SelectableListSection(
            title: title,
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
    
}
