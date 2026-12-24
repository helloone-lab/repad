import Foundation
import SystemConfiguration

struct PairingNetwork {
    struct Address {
        let device: String
        let ip: String
    }

    static func ranked(_ addresses: [Address], primary: String?) -> [String] {
        var priority = [String:Int]()
        for address in addresses where address.device.hasPrefix("en") {
            let octets = address.ip.split(separator: ".", omittingEmptySubsequences: false)
            guard octets.count == 4, octets.allSatisfy({UInt8($0) != nil}),
                  let a = Int(octets[0]), let b = Int(octets[1]),
                  a > 0, a < 224, a != 127, !(a == 169 && b == 254) else { continue }
            let lan = a == 10 || (a == 172 && (16...31).contains(b)) || (a == 192 && b == 168)
            let rank = (lan ? 0 : 2) + (address.device == primary ? 0 : 1)
            priority[address.ip] = min(priority[address.ip] ?? rank, rank)
        }
        return priority.keys.sorted { (priority[$0]!, $0) < (priority[$1]!, $1) }
    }

    static func current() -> [String]? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0 else { return nil }
        defer { freeifaddrs(head) }
        var addresses = [Address]()
        var it = head
        let required = UInt32(IFF_UP | IFF_RUNNING)
        while let item = it?.pointee {
            it = item.ifa_next
            guard item.ifa_flags & required == required,
                  let addr = item.ifa_addr, addr.pointee.sa_family == AF_INET else { continue }
            var host = [CChar](repeating: 0, count: 64)
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, 64, nil, 0, NI_NUMERICHOST) == 0 {
                addresses.append(Address(device: String(cString: item.ifa_name), ip: String(cString: host)))
            }
        }
        let state = SCDynamicStoreCopyValue(nil, "State:/Network/Global/IPv4" as CFString) as? [String:Any]
        return ranked(addresses, primary: state?["PrimaryInterface"] as? String)
    }

    var manual: String?
    mutating func selection(_ ips: [String]) -> String? {
        if let manual, ips.contains(manual) { return manual }
        manual = nil
        return ips.first
    }
}
