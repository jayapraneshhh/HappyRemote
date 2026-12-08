import Foundation
import Network
import Combine

@MainActor
final class RemoteClient: ObservableObject {
    @Published var isConnected = false
    @Published var statusText = "Disconnected"
    @Published var latencyMs: Int? = nil
    @Published var discoveredMacs: [DiscoveredMac] = []

    @Published var hostIP: String = UserDefaults.standard.string(forKey: "HappyRemoteHostIP") ?? "192.168.1.2" {
        didSet { UserDefaults.standard.set(hostIP, forKey: "HappyRemoteHostIP") }
    }
    @Published var port: UInt16 = {
        let saved = UserDefaults.standard.integer(forKey: "HappyRemotePort")
        return saved > 0 ? UInt16(saved) : 9090
    }() {
        didSet { UserDefaults.standard.set(Int(port), forKey: "HappyRemotePort") }
    }
    @Published var sensitivity: Double = {
        let saved = UserDefaults.standard.double(forKey: "HappyRemoteSensitivity")
        return saved > 0 ? saved : 1.5
    }() {
        didSet { UserDefaults.standard.set(sensitivity, forKey: "HappyRemoteSensitivity") }
    }
    @Published var scrollSpeed: Double = {
        let saved = UserDefaults.standard.double(forKey: "HappyRemoteScrollSpeed")
        return saved > 0 ? saved : 1.2
    }() {
        didSet { UserDefaults.standard.set(scrollSpeed, forKey: "HappyRemoteScrollSpeed") }
    }
    @Published var naturalScrolling: Bool = {
        if UserDefaults.standard.object(forKey: "HappyRemoteNaturalScroll") == nil { return true }
        return UserDefaults.standard.bool(forKey: "HappyRemoteNaturalScroll")
    }() {
        didSet { UserDefaults.standard.set(naturalScrolling, forKey: "HappyRemoteNaturalScroll") }
    }
    @Published var hapticsEnabled: Bool = {
        if UserDefaults.standard.object(forKey: "HappyRemoteHaptics") == nil { return true }
        return UserDefaults.standard.bool(forKey: "HappyRemoteHaptics")
    }() {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "HappyRemoteHaptics") }
    }

    private var connection: NWConnection?
    private var browser: NWBrowser?
    private var pingTimer: Timer?
    private let encoder = JSONEncoder()

    func startDiscovery() {
        browser?.cancel()
        let params = NWParameters()
        params.includePeerToPeer = true
        let browser = NWBrowser(for: .bonjour(type: "_happyremote._tcp", domain: nil), using: params)

        browser.browseResultsChangedHandler = { [weak self] results, _ in
            Task { @MainActor in
                guard let self else { return }
                self.discoveredMacs = results.compactMap { result in
                    guard case .service(let name, _, _, _) = result.endpoint else { return nil }
                    return DiscoveredMac(id: name, name: name, host: self.hostIP, port: self.port)
                }
            }
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    func connect() {
        disconnect()
        let trimmedHost = hostIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedHost.isEmpty else {
            statusText = "Enter Mac IP"
            return
        }

        statusText = "Connecting..."
        let endpoint = NWEndpoint.Host(trimmedHost)
        let nwPort = NWEndpoint.Port(rawValue: port) ?? 9090
        let conn = NWConnection(host: endpoint, port: nwPort, using: .tcp)

        conn.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                guard let self else { return }
                switch state {
                case .ready:
                    self.isConnected = true
                    self.statusText = "Connected"
                    self.startPingLoop()
                case .waiting(let error):
                    self.isConnected = false
                    self.statusText = "Waiting: \(error.localizedDescription)"
                case .failed(let error):
                    self.isConnected = false
                    self.statusText = "Failed: \(error.localizedDescription)"
                case .cancelled:
                    self.isConnected = false
                    self.statusText = "Disconnected"
                default:
                    break
                }
            }
        }

        conn.start(queue: .global(qos: .userInteractive))
        self.connection = conn
        receiveLoop(on: conn)
    }

    func disconnect() {
        pingTimer?.invalidate()
        pingTimer = nil
        connection?.cancel()
        connection = nil
        isConnected = false
        latencyMs = nil
        statusText = "Disconnected"
    }

    func send(_ command: RemoteCommand) {
        guard isConnected, let conn = connection else { return }
        do {
            var data = try encoder.encode(command)
            data.append(0x0A)
            conn.send(content: data, completion: .contentProcessed { _ in })
        } catch {
            // Ignore malformed encode
        }
    }

    nonisolated private func receiveLoop(on conn: NWConnection) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 1024) { [weak self] content, _, isComplete, error in
            guard let self else { return }

            if let content, let text = String(data: content, encoding: .utf8), text.hasPrefix("PONG:") {
                let parts = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
                if parts.count == 2, let sentTime = TimeInterval(parts[1]) {
                    let rtt = max(1, Int((Date().timeIntervalSince1970 - sentTime) * 1000))
                    Task { @MainActor in
                        self.latencyMs = rtt
                    }
                }
            }

            if isComplete || error != nil {
                Task { @MainActor in
                    self.isConnected = false
                    self.statusText = "Disconnected"
                }
                return
            }

            self.receiveLoop(on: conn)
        }
    }

    private func startPingLoop() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.send(.ping(timestamp: Date().timeIntervalSince1970))
            }
        }
    }
}
