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
        Picker(Loc.Picker.title, selection: $selection) {
            Text(Loc.Picker.wifi)
                .frame(width: 140)
                .tag("wifi")
            Text(Loc.Picker.ethernet)
                .frame(width: 140)
                .tag("ethernet")
        }
        .labelsHidden()
        .pickerStyle(SegmentedPickerStyle())
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    @Previewable @State var selection: String = "wifi"
    AdapterPickerView(selection: $selection)
}
