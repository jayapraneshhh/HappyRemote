import Foundation
import Network
import CoreGraphics
import Combine

#if os(macOS) && !targetEnvironment(macCatalyst)
import ApplicationServices
#endif

@MainActor
final class MacReceiverServer: ObservableObject {
    @Published var isListening = false
    @Published var clientCount = 0
    @Published var lastEventText = "Waiting for iPhone 17..."
    @Published var accessibilityTrusted: Bool = {
        #if os(macOS) && !targetEnvironment(macCatalyst)
        return AXIsProcessTrusted()
        #else
        return false
        #endif
    }()

    private var listener: NWListener?
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    private let port: UInt16 = 9090
    private let eventQueue = DispatchQueue(label: "com.happyremote.mac.events", qos: .userInteractive)

    func start() {
        #if os(macOS) && !targetEnvironment(macCatalyst)
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        accessibilityTrusted = AXIsProcessTrustedWithOptions(options)
        #endif

        listener?.cancel()

        do {
            let nwPort = NWEndpoint.Port(rawValue: port) ?? 9090
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            if let tcpOptions = params.defaultProtocolStack.transportProtocol as? NWProtocolTCP.Options {
                tcpOptions.noDelay = true
            }

            let newListener = try NWListener(using: params, on: nwPort)
            newListener.service = NWListener.Service(name: "MacBook Air M4", type: "_happyremote._tcp")

            let serverRef = self
            newListener.stateUpdateHandler = { state in
                Task { @MainActor in
                    switch state {
                    case .ready:
                        serverRef.isListening = true
                        serverRef.lastEventText = "Listening on port \(serverRef.port)"
                    case .failed(let error):
                        serverRef.isListening = false
                        serverRef.lastEventText = "Listener failed: \(error.localizedDescription)"
                    default:
                        break
                    }
                }
            }

            newListener.newConnectionHandler = { conn in
                Task { @MainActor in
                    serverRef.setupConnection(conn)
                }
            }

            newListener.start(queue: eventQueue)
            self.listener = newListener
        } catch {
            lastEventText = "Error: \(error.localizedDescription)"
        }
    }

    private func setupConnection(_ conn: NWConnection) {
        let id = ObjectIdentifier(conn)
        connections[id] = conn
        let serverRef = self

        conn.stateUpdateHandler = { state in
            Task { @MainActor in
                serverRef.clientCount = serverRef.connections.count
                switch state {
                case .ready:
                    serverRef.lastEventText = "iPhone connected"
                case .failed, .cancelled:
                    serverRef.connections.removeValue(forKey: id)
                    serverRef.clientCount = serverRef.connections.count
                default:
                    break
                }
            }
        }

        conn.start(queue: eventQueue)
        Self.receiveLine(from: conn, id: id, server: serverRef, buffer: Data())
    }

    nonisolated private static func receiveLine(
        from conn: NWConnection,
        id: ObjectIdentifier,
        server: MacReceiverServer,
        buffer: Data
    ) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, isComplete, error in
            var currentBuffer = buffer
            if let data, !data.isEmpty {
                currentBuffer.append(data)
                while let newlineRange = currentBuffer.firstRange(of: Data([0x0A])) {
                    let lineData = currentBuffer.subdata(in: currentBuffer.startIndex..<newlineRange.lowerBound)
                    currentBuffer.removeSubrange(currentBuffer.startIndex..<newlineRange.upperBound)
                    handleMessage(lineData, replyTo: conn, server: server)
                }
            }

            if isComplete || error != nil {
                Task { @MainActor in
                    server.connections.removeValue(forKey: id)
                    server.clientCount = server.connections.count
                }
                return
            }

            receiveLine(from: conn, id: id, server: server, buffer: currentBuffer)
        }
    }

    nonisolated private static func handleMessage(
        _ data: Data,
        replyTo conn: NWConnection,
        server: MacReceiverServer
    ) {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else { return }

        switch type {
        case "move":
            let dx = json["dx"] as? Double ?? 0
            let dy = json["dy"] as? Double ?? 0
            moveCursor(dx: dx, dy: dy)

        case "click":
            let button = json["button"] as? String ?? "left"
            clickMouse(button: button)
            Task { @MainActor in server.lastEventText = "Click: \(button)" }

        case "scroll":
            let dx = json["dx"] as? Double ?? 0
            let dy = json["dy"] as? Double ?? 0
            scrollWheel(dx: dx, dy: dy)

        case "four_finger_swipe":
            let direction = json["direction"] as? String ?? ""
            handleFourFingerSwipe(direction: direction)
            Task { @MainActor in server.lastEventText = "4-Finger Swipe: \(direction)" }

        case "text":
            if let text = json["value"] as? String {
                typeUnicodeString(text)
                Task { @MainActor in server.lastEventText = "Text: \(text)" }
            }

        case "key":
            if let name = json["name"] as? String {
                pressSpecialKey(name: name)
                Task { @MainActor in server.lastEventText = "Key: \(name)" }
            }

        case "ping":
            if let ts = json["timestamp"] as? Double {
                let pong = Data("PONG:\(ts)\n".utf8)
                conn.send(content: pong, completion: .contentProcessed { _ in })
            }

        default:
            break
        }
    }

    nonisolated private static func currentCursorLocation() -> CGPoint {
        let event = CGEvent(source: nil)
        return event?.location ?? .zero
    }

    nonisolated private static func moveCursor(dx: Double, dy: Double) {
        let loc = currentCursorLocation()
        let next = CGPoint(x: loc.x + dx, y: loc.y + dy)
        CGWarpMouseCursorPosition(next)
    }

    nonisolated private static func clickMouse(button: String) {
        let loc = currentCursorLocation()
        if button == "right" {
            let down = CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: loc, mouseButton: .right)
            let up = CGEvent(mouseEventSource: nil, mouseType: .rightMouseUp, mouseCursorPosition: loc, mouseButton: .right)
            down?.post(tap: .cghidEventTap)
            up?.post(tap: .cghidEventTap)
        } else {
            let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: loc, mouseButton: .left)
            let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: loc, mouseButton: .left)
            down?.post(tap: .cghidEventTap)
            up?.post(tap: .cghidEventTap)
        }
    }

    nonisolated private static func scrollWheel(dx: Double, dy: Double) {
        if let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0) {
            event.post(tap: .cghidEventTap)
        }
    }

    nonisolated private static func handleFourFingerSwipe(direction: String) {
        switch direction {
        case "left":
            postKeyCombo(keyCode: 124, flags: .maskControl)
        case "right":
            postKeyCombo(keyCode: 123, flags: .maskControl)
        case "up":
            pressSpecialKey(name: "missionControl")
        default:
            break
        }
    }

    nonisolated private static func typeUnicodeString(_ string: String) {
        for scalar in string.unicodeScalars {
            var chars = Array(String(scalar).utf16)
            if let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true),
               let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) {
                down.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: &chars)
                up.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: &chars)
                down.post(tap: .cghidEventTap)
                up.post(tap: .cghidEventTap)
            }
        }
    }

    nonisolated private static func pressSpecialKey(name: String) {
        switch name {
        case "return": postKeyCombo(keyCode: 36, flags: [])
        case "backspace": postKeyCombo(keyCode: 51, flags: [])
        case "escape": postKeyCombo(keyCode: 53, flags: [])
        case "tab": postKeyCombo(keyCode: 48, flags: [])
        case "left": postKeyCombo(keyCode: 123, flags: [])
        case "right": postKeyCombo(keyCode: 124, flags: [])
        case "down": postKeyCombo(keyCode: 125, flags: [])
        case "up": postKeyCombo(keyCode: 126, flags: [])
        case "spotlight": postKeyCombo(keyCode: 49, flags: .maskCommand)
        default: break
        }
    }

    nonisolated private static func postKeyCombo(keyCode: CGKeyCode, flags: CGEventFlags) {
        let down = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false)
        down?.flags = flags
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}
