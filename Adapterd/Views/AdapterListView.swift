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
        VStack(alignment: .leading, spacing: 0) {
            Text("Adapter")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
                .padding(.vertical, 4)

            if isLoading && adapters.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .controlSize(.small)
                    Spacer()
                }
                .padding(.vertical, 8)
            } else {
                ForEach(adapters, id: \.self) { adapter in
                    AdapterRowView(adapter: adapter, isSelected: adapter == selectedAdapter, onSelect: { selectedAdapter = adapter })
                }
            }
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
