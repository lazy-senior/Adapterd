//
//  AdapterRowView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI
import CoreWLAN

struct WifiRowView: View {
    let network: CWNetwork
    let isSelected: Bool
    let onSelect:() -> Void
    
    @State private var isHovered: Bool = false
    
    var body: some View {
        Button(action: onSelect) {
            HStack {
                Label{
                    if let ssid = network.ssid {
                        Text(ssid).font(.default)
                    }
                } icon:{
                    Image(systemName: "wifi", variableValue: signalStrengthValue)
                        .font(.title3)
                        .frame(width: 28, height: 28)
                        .background {
                            Circle()
                                .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.12))
                        }
                }
                
                Spacer()
                
                Text(bandText)
                    .font(.footnote)
               
                //only display lock when secured
                if isSecured {
                    Image(systemName: "lock.fill")
                        .frame(width: 12)
                } else {
                    Image(systemName: "lock.open.fill")
                        .frame(width: 12)
                }
                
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
    let adapter = "Adapter 1"
    let isSelected = false
    let onSelect: () -> Void = { }
    AdapterRowView(
        adapter: adapter, isSelected: isSelected, onSelect: onSelect
    )
}
