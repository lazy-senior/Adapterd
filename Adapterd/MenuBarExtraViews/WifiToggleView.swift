//
//  WifiToggleView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI

struct WifiToggleView: View {
    @Binding var enabled: Bool
    
    var body: some View {
        HStack {
            Text(Loc.Toggle.label).fontWeight(.bold)

            Spacer()

            Toggle(Loc.Toggle.label, isOn: $enabled)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}

#Preview {
    @State var wifiEnabled: Bool = false
    WifiToggleView(enabled: $wifiEnabled)
}
