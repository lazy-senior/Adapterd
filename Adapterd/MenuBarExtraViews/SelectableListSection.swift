//
//  SelectableListSection.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 23.05.26.
//

import SwiftUI

struct SelectableListSection<Item: Hashable, RowContent: View>: View {
    let title: String
    let items: [Item]
    let isLoading: Bool
    let scrollHeight: CGFloat?
    let rowContent: (Item) -> RowContent

    init(
        title: String,
        items: [Item],
        isLoading: Bool,
        scrollHeight: CGFloat? = nil,
        @ViewBuilder rowContent: @escaping (Item) -> RowContent
    ) {
        self.title = title
        self.items = items
        self.isLoading = isLoading
        self.scrollHeight = scrollHeight
        self.rowContent = rowContent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
                .padding(.vertical, 4)

            if isLoading && items.isEmpty {
                loadingIndicator
            } else if let scrollHeight, items.count > 1 {
                ScrollView {
                    VStack(spacing: 0) {
                        rows
                    }
                }
                .frame(height: scrollHeight)
            } else {
                rows
            }
        }
    }

    private var loadingIndicator: some View {
        HStack {
            Spacer()
            ProgressView()
                .controlSize(.small)
            Spacer()
        }
        .padding(.vertical, 8)
    }

    private var rows: some View {
        ForEach(items, id: \.self) { item in
            rowContent(item)
        }
    }
}
