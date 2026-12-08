import Foundation

enum RemoteCommand: Encodable {
    case move(dx: Double, dy: Double)
    case click(button: String) // "left", "right"
    case scroll(dx: Double, dy: Double)
    case fourFingerSwipe(direction: String, dx: Double, dy: Double)
    case text(value: String)
    case key(name: String) // "return", "backspace", "escape", "tab", "up", "down", "left", "right", "spotlight", "missionControl"
    case ping(timestamp: TimeInterval)

    private enum CodingKeys: String, CodingKey {
        case type, dx, dy, button, direction, value, name, timestamp
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .move(let dx, let dy):
            try container.encode("move", forKey: .type)
            try container.encode(dx, forKey: .dx)
            try container.encode(dy, forKey: .dy)
        case .click(let button):
            try container.encode("click", forKey: .type)
            try container.encode(button, forKey: .button)
        case .scroll(let dx, let dy):
            try container.encode("scroll", forKey: .type)
            try container.encode(dx, forKey: .dx)
            try container.encode(dy, forKey: .dy)
        case .fourFingerSwipe(let direction, let dx, let dy):
            try container.encode("four_finger_swipe", forKey: .type)
            try container.encode(direction, forKey: .direction)
            try container.encode(dx, forKey: .dx)
            try container.encode(dy, forKey: .dy)
        case .text(let value):
            try container.encode("text", forKey: .type)
            try container.encode(value, forKey: .value)
        case .key(let name):
            try container.encode("key", forKey: .type)
            try container.encode(name, forKey: .name)
        case .ping(let timestamp):
            try container.encode("ping", forKey: .type)
            try container.encode(timestamp, forKey: .timestamp)
        }
    }
}

struct DiscoveredMac: Identifiable, Hashable {
    let id: String
    let name: String
    let host: String
    let port: UInt16
}
