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
    let onSelect:() -> Void
    
    @State private var isHovered: Bool = false
    
    var body: some View {
        Button(action: onSelect) {
            HStack {
                Label(adapter, systemImage: "network")
                
                Spacer()
                
                if isSelected{
                    Image(systemName: "checkmark")
                }
            }
        }
        .buttonStyle(.borderless)
        .background {
            if isSelected || isHovered {
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.08))
            }
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

#Preview {
    let adapter = "Adapter 1"
    let isSelected = false
    let onSelect: () -> Void = { }
    AdapterRowView(
        adapter: adapter, isSelected: isSelected, onSelect: onSelect
    )
}
