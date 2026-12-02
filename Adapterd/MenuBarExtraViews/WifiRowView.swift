//
//  WifiRowView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI
import CoreWLAN

enum WifiRowIconStyle {
    case signal
    case password
}

struct WifiRowView: View {
    let network: CWNetwork
    let isSelected: Bool
    let iconStyle: WifiRowIconStyle
    let onSelect: () -> Void

    init(
        network: CWNetwork,
        isSelected: Bool,
        iconStyle: WifiRowIconStyle = .signal,
        onSelect: @escaping () -> Void
    ) {
        self.network = network
        self.isSelected = isSelected
        self.iconStyle = iconStyle
        self.onSelect = onSelect
    }

    var body: some View {
        if let ssid = network.ssid {
            SelectableRowView(
                title: ssid,
                isSelected: isSelected,
                onSelect: onSelect
            ) {
                switch iconStyle {
                case .signal where network.isPersonalHotspot:
                    Image(systemName: "personalhotspot")
                case .signal:
                    Image(systemName: "wifi", variableValue: signalStrengthValue)
                case .password:
                    Image(systemName: "key.fill")
                }
            } trailing: {
                Text(bandText)
                    .font(.footnote)

                Image(systemName: isSecured ? "lock.fill" : "lock.open.fill")
                    .frame(width: 12)
            }
        }
    }

    private var bandText: String {
        WiFiBand(network.wlanChannel?.channelBand).label ?? Loc.Row.unknownBand
    }

    private var isSecured: Bool {
        !network.supportsSecurity(.none)
    }

    private var signalStrengthValue: Double {
        SignalStrength.bars(forRSSI: network.rssiValue)
    }
}

#Preview {

}
