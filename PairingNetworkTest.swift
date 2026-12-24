@main struct NetworkTest {
    static func main() {
        let first = "192.168.88.163", second = "10.0.0.2"
        let entries = ["169.254.71.92", "0.0.0.0", "127.0.0.1", "224.0.0.1", first, first].map {
            PairingNetwork.Address(device: "en1", ip: $0)
        } + [.init(device: "en2", ip: second), .init(device: "utun0", ip: "10.8.0.2")]
        let ips = PairingNetwork.ranked(entries, primary: "en1")
        precondition(ips == [first, second])
        precondition(PairingNetwork.ranked(entries, primary: "en2") == [second, first])
        var net = PairingNetwork()
        precondition(net.selection([]) == nil)
        precondition(net.selection(ips) == first)
        net.manual = second
        precondition(net.selection(ips) == second)
        precondition(net.selection([first]) == first && net.manual == nil)
        precondition(net.selection([]) == nil && net.selection([second]) == second)
        print("Network checks OK", PairingNetwork.current() ?? [])
    }
}
