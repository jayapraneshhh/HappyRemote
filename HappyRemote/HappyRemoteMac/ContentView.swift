import SwiftUI

struct ContentView: View {
    @StateObject private var server = MacReceiverServer()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Circle()
                    .fill(server.isListening ? Color.green : Color.orange)
                    .frame(width: 10, height: 10)
                Text("HappyRemote Receiver")
                    .font(.headline)
                Spacer()
                Text("Port 9090")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            Text(server.lastEventText)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack {
                Text("Clients connected: \(server.clientCount)")
                    .font(.caption)
                Spacer()
                Button("Restart Server") {
                    server.start()
                }
                .buttonStyle(.bordered)
            }

            Divider()

            if !server.accessibilityTrusted {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Accessibility permission is required so HappyRemote can move the cursor, click, scroll, and type.")
                        .font(.caption)
                        .foregroundStyle(.orange)

                    Button("Open Accessibility Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                Text("Accessibility granted — ready for iPhone 17 input.")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .padding(20)
        .frame(width: 380, height: 220)
        .onAppear {
            server.start()
        }
    }
}
