//
//  AdapterPicker.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI

struct AdapterPickerView: View {
    @Binding var selection: String
    var body: some View {
        Picker("Adapter", selection: $selection) {
            Text("Wi-Fi")
                .frame(width: 140)
                .tag("wifi")
            Text("Ethernet")
                .frame(width: 140)
                .tag("ethernet")
            Text("Bluetooth")
                .frame(width: 140)
                .tag("bluetooth")
        }
        .labelsHidden()
        .pickerStyle(SegmentedPickerStyle())
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    @State var selection: String = "wifi"
    AdapterPickerView(selection: $selection)
}
