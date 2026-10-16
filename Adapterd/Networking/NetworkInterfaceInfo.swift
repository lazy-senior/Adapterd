//
//  NetworkInterfaceInfo.swift
//  Adapterd
//

import Foundation
import SystemConfiguration

struct NetworkInterfaceInfo: Hashable {
    let bsdName: String
    let displayName: String
    let interfaceType: String
    let hardwareAddress: String
    let ipAddress: String
    let ipv6Address: String
    let isUp: Bool

    init() {
        bsdName = ""
        displayName = ""
        interfaceType = ""
        hardwareAddress = ""
        ipAddress = ""
        ipv6Address = ""
        isUp = false
    }

    init(interface: SCNetworkInterface) {
        self.bsdName = SCNetworkInterfaceGetBSDName(interface) as String? ?? ""
        self.displayName = SCNetworkInterfaceGetLocalizedDisplayName(interface) as String? ?? ""
        self.interfaceType = SCNetworkInterfaceGetInterfaceType(interface) as String? ?? ""
        self.hardwareAddress = SCNetworkInterfaceGetHardwareAddressString(interface) as String? ?? ""
        self.ipAddress = ipv4Address(forBSDName: self.bsdName)
        self.ipv6Address = ipv6Address(forBSDName: self.bsdName)
        self.isUp = interfaceIsUp(forBSDName: self.bsdName)
    }

    private func ipv4Address(forBSDName name: String) -> String {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return "" }
        defer { freeifaddrs(ifaddr) }

        var current: UnsafeMutablePointer<ifaddrs>? = first
        while let ptr = current {
            let iface = ptr.pointee
            if String(cString: iface.ifa_name) == name, let address = iface.ifa_addr {
                if address.pointee.sa_family == sa_family_t(AF_INET) {
                    var inet = sockaddr_in()
                    memcpy(&inet, address, MemoryLayout<sockaddr_in>.size)
                    var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    inet_ntop(AF_INET, &inet.sin_addr, &buffer, socklen_t(MemoryLayout<CChar>.size * buffer.count))
                    return String(cString: buffer)
                }
            }
            current = ptr.pointee.ifa_next
        }

        return ""
    }

    private func ipv6Address(forBSDName name: String) -> String {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return "" }
        defer { freeifaddrs(ifaddr) }

        var current: UnsafeMutablePointer<ifaddrs>? = first
        while let ptr = current {
            let iface = ptr.pointee
            if String(cString: iface.ifa_name) == name, let address = iface.ifa_addr {
                if address.pointee.sa_family == sa_family_t(AF_INET6) {
                    var inet6 = sockaddr_in6()
                    memcpy(&inet6, address, MemoryLayout<sockaddr_in6>.size)
                    var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    inet_ntop(AF_INET6, &inet6.sin6_addr, &buffer, socklen_t(MemoryLayout<CChar>.size * buffer.count))
                    return String(cString: buffer)
                }
            }
            current = ptr.pointee.ifa_next
        }

        return ""
    }

    private func interfaceIsUp(forBSDName name: String) -> Bool {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }

        var current: UnsafeMutablePointer<ifaddrs>? = first
        while let ptr = current {
            let iface = ptr.pointee
            if String(cString: iface.ifa_name) == name {
                // IFF_UP = 0x01
                return iface.ifa_flags & 0x1 != 0
            }
            current = ptr.pointee.ifa_next
        }

        return false
    }
}
