//
//  AdapterRowView.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 21.05.26.
//

import SwiftUI
import CoreWLAN

struct WifiKnwonRowView: View {
    let network: CWNetworkProfile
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
                    Image(systemName: "wifi")
                        .font(.title3)
                        .frame(width: 28, height: 28)
                        .background {
                            Circle()
                                .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.12))
                        }
                }
                
                Spacer()
                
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
    
    private var isSecured: Bool {
        network.security != .none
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
