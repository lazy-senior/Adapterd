//
//  NetworkInterfaceInfo.swift
//  Adapterd
//
//  Created by Vinzenz Boening on 25.05.26.
//


import SystemConfiguration

struct NetworkInterfaceInfo: Hashable {
    let bsdName: String
    let displayName: String
    let interfaceType: String
    let hardwareAddress: String

    init() {
        bsdName = ""
        displayName = ""
        interfaceType = ""
        hardwareAddress = ""
    }
    
    init(interface: SCNetworkInterface) {
        self.bsdName = SCNetworkInterfaceGetBSDName(interface) as String? ?? ""
        self.displayName = SCNetworkInterfaceGetLocalizedDisplayName(interface) as String? ?? ""
        self.interfaceType = SCNetworkInterfaceGetInterfaceType(interface) as String? ?? ""
        self.hardwareAddress = SCNetworkInterfaceGetHardwareAddressString(interface) as String? ?? ""
    }
}
