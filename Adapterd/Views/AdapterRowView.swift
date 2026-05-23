//
//  AdapterRowView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI

struct AdapterRowView: View {
    let adapter: String
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        SelectableRowView(
            title: adapter,
            isSelected: isSelected,
            onSelect: onSelect
        ) {
            Image(systemName: "network")
        }
    }
}

#Preview {
    AdapterRowView(
        adapter: "Adapter 1",
        isSelected: false,
        onSelect: { }
    )
}
