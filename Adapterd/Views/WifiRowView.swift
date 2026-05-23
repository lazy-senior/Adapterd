//
//  WifiRowView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI
import CoreWLAN

struct WifiRowView: View {
    let network: CWNetwork
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        if let ssid = network.ssid {
            SelectableRowView(
                title: ssid,
                isSelected: isSelected,
                onSelect: onSelect
            ) {
                Image(systemName: "wifi", variableValue: signalStrengthValue)
            } trailing: {
                Text(bandText)
                    .font(.footnote)

                Image(systemName: isSecured ? "lock.fill" : "lock.open.fill")
                    .frame(width: 12)
            }
        }
    }

    private var bandText: String {
        switch network.wlanChannel?.channelBand {
        case .band2GHz:
            return "2 GHz"
        case .band5GHz:
            return "5 GHz"
        case .band6GHz:
            return "6 GHz"
        case .bandUnknown, nil:
            return "Unknown"
        @unknown default:
            return "Unknown"
        }
    }

    private var isSecured: Bool {
        !network.supportsSecurity(.none)
    }

    private var signalStrengthValue: Double {
        switch network.rssiValue {
        case let rssi where rssi >= -60:
            return 1.0
        case let rssi where rssi >= -75:
            return 0.66
        default:
            return 0.33
        }
    }
}

#Preview {
    AdapterRowView(
        adapter: "Adapter 1",
        isSelected: false,
        onSelect: { }
    )
}
