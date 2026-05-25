//
//  AdapterRowView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI

struct AdapterRowView: View {
    let adapter: NetworkInterfaceInfo
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        SelectableRowView(
            title: adapter.displayName,
            isSelected: isSelected,
            onSelect: onSelect
        ) {
            Image(systemName: "network")
        } trailing: {
            Text(adapter.hardwareAddress)
                .font(.footnote)
        }
    }
}

#Preview {
}
