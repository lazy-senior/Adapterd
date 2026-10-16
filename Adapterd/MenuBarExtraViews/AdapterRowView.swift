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
            onSelect: { selectedAdapter = adapter }
        ) {
            Image(systemName: "network")
        } trailing: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Image(systemName: adapter.isUp ? "arrow.down.up" : "xmark.circle")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(adapter.ipAddress.isEmpty ? "—" : adapter.ipAddress)
                        .font(.footnote)
                        .monospacedDigit()
                }
                if !adapter.ipv6Address.isEmpty {
                    Text(adapter.ipv6Address)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                if !adapter.hardwareAddress.isEmpty {
                    Text(adapter.hardwareAddress)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

#Preview {
}
