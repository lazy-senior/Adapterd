//
//  MenuBarContentView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 18.05.26.
//

import SwiftUI


struct MenuBarContentView: View {
    @StateObject private var monitor = NetworkMonitor()
    @State private var selectedAdapter: String = ""
    @State private var selection: String = "wifi"
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdapterPickerView(selection: $selection)

            Divider()
                .padding(.vertical, 12)
        
            AdapterListView(
                adapters: monitor.networkAdapters,
                selectedAdapter: $selectedAdapter
            )
            
        }
        .listStyle(.inset)
        .padding(12)
        .frame(width: 320)
        .onAppear {
            monitor.start()

            if selectedAdapter.isEmpty {
                selectedAdapter = monitor.networkAdapters.first ?? ""
            }

        }
        .onDisappear {
            monitor.stop()
        }
    }

}

#Preview {
    MenuBarContentView()
}
