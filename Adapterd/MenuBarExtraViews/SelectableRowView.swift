//
//  SelectableRowView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 23.05.26.
//

import SwiftUI

struct SelectableRowView<Icon: View, Trailing: View>: View {
    let title: String
    let isSelected: Bool
    let onSelect: () -> Void
    let icon: () -> Icon
    let trailing: () -> Trailing

    @State private var isHovered = false

    init(
        title: String,
        isSelected: Bool,
        onSelect: @escaping () -> Void,
        @ViewBuilder icon: @escaping () -> Icon,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.isSelected = isSelected
        self.onSelect = onSelect
        self.icon = icon
        self.trailing = trailing
    }

    var body: some View {
        Button(action: onSelect) {
            HStack {
                Label {
                    Text(title).font(.default)
                } icon: {
                    icon()
                        .font(.title3)
                        .frame(width: 28, height: 28)
                        .background {
                            Circle()
                                .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.12))
                        }
                }

                Spacer()
                trailing()
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 4)
            .foregroundStyle(.white)
        }
        .buttonStyle(.borderless)
        .background {
            if isHovered {
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.08))
            }
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
