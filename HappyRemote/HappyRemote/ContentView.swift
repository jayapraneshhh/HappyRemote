import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var client = RemoteClient()
    @FocusState private var keyboardFocused: Bool

    @State private var quickText = ""
    @State private var keyboardBridgeText = ""
    @State private var showConnectSheet = false
    @State private var showSettingsPopover = false

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                Color(red: 0.043, green: 0.051, blue: 0.071)
                    .ignoresSafeArea()

                if isLandscape {
                    landscapeWorkspace(size: geo.size)
                } else {
                    portraitWorkspace
                }
            }
            .overlay(alignment: .topLeading) {
                topLeftSettingsCluster
                    .padding(.top, 8)
                    .padding(.leading, 12)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            client.startDiscovery()
        }
        .sheet(isPresented: $showConnectSheet) {
            connectSheetView
        }
    }

    // MARK: - Dedicated Top-Left Settings Section
    private var topLeftSettingsCluster: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showSettingsPopover.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "slider.horizontal.3")
                        Text("Settings")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
                }

                Button {
                    showConnectSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(client.isConnected ? Color.green : Color.orange)
                            .frame(width: 8, height: 8)
                        Text(client.isConnected ? (client.latencyMs.map { "\($0)ms" } ?? "Live") : "Connect")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
                }
            }

            if showSettingsPopover {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Cursor Speed: \(String(format: "%.1fx", client.sensitivity))")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                        Slider(value: $client.sensitivity, in: 0.5...3.0, step: 0.1)
                            .tint(.cyan)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Scroll Speed: \(String(format: "%.1fx", client.scrollSpeed))")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                        Slider(value: $client.scrollSpeed, in: 0.5...3.0, step: 0.1)
                            .tint(.cyan)
                    }

                    Toggle("Natural Scroll", isOn: $client.naturalScrolling)
                        .font(.caption)
                        .tint(.cyan)

                    Toggle("Haptics", isOn: $client.hapticsEnabled)
                        .font(.caption)
                        .tint(.cyan)

                    HStack(spacing: 8) {
                        Button("Disconnect") {
                            client.disconnect()
                            showSettingsPopover = false
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)

                        Spacer()

                        Button("Done") {
                            showSettingsPopover = false
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.cyan)
                    }
                }
                .padding(12)
                .frame(width: 240)
                .background(Color(red: 0.09, green: 0.11, blue: 0.15))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14).stroke(Color.cyan.opacity(0.25), lineWidth: 1)
                )
            }
        }
    }

    // MARK: - Portrait Layout
    private var portraitWorkspace: some View {
        VStack(spacing: 12) {
            Spacer().frame(height: 44)

            // Quick shortcut strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    shortcutPill("Spotlight", icon: "magnifyingglass") {
                        client.send(.key(name: "spotlight"))
                    }
                    shortcutPill("Mission", icon: "rectangle.3.group") {
                        client.send(.key(name: "missionControl"))
                    }
                    shortcutPill("Esc", icon: "escape") {
                        client.send(.key(name: "escape"))
                    }
                    shortcutPill("Return", icon: "return") {
                        client.send(.key(name: "return"))
                    }
                    shortcutPill("Back", icon: "delete.left") {
                        client.send(.key(name: "backspace"))
                    }
                }
                .padding(.horizontal, 14)
            }

            // Trackpad + Mouse buttons
            VStack(spacing: 8) {
                MultiTouchTrackpadView(
                    sensitivity: client.sensitivity,
                    scrollSpeed: client.scrollSpeed,
                    naturalScrolling: client.naturalScrolling,
                    onMove: { dx, dy in client.send(.move(dx: dx, dy: dy)) },
                    onLeftClick: {
                        triggerHaptic(.light)
                        client.send(.click(button: "left"))
                    },
                    onRightClick: {
                        triggerHaptic(.medium)
                        client.send(.click(button: "right"))
                    },
                    onScroll: { dx, dy in client.send(.scroll(dx: dx, dy: dy)) },
                    onFourFingerSwipe: { direction, dx, dy in
                        triggerHaptic(.medium)
                        client.send(.fourFingerSwipe(direction: direction, dx: dx, dy: dy))
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )

                HStack(spacing: 10) {
                    Button {
                        triggerHaptic(.light)
                        client.send(.click(button: "left"))
                    } label: {
                        Text("Left Click")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    Button {
                        triggerHaptic(.medium)
                        client.send(.click(button: "right"))
                    } label: {
                        Text("Right Click")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
            .padding(.horizontal, 14)

            // Quick text / keyboard bar
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    TextField("Type or paste text to Mac...", text: $quickText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    Button {
                        let trimmed = quickText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        client.send(.text(value: trimmed))
                        quickText = ""
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .padding(11)
                            .background(Color.cyan)
                            .foregroundStyle(.black)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    Button {
                        keyboardFocused.toggle()
                    } label: {
                        Image(systemName: "keyboard")
                            .padding(11)
                            .background(keyboardFocused ? Color.cyan : Color(red: 0.078, green: 0.094, blue: 0.129))
                            .foregroundStyle(keyboardFocused ? .black : .white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }

                // Hidden live keystroke capturer
                TextField("", text: $keyboardBridgeText)
                    .focused($keyboardFocused)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .onChange(of: keyboardBridgeText) { _, newValue in
                        if let last = newValue.last {
                            client.send(.text(value: String(last)))
                        } else if newValue.isEmpty {
                            client.send(.key(name: "backspace"))
                        }
                        keyboardBridgeText = ""
                    }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Landscape Full-Screen Mouse + Keyboard
    private func landscapeWorkspace(size: CGSize) -> some View {
        HStack(spacing: 10) {
            // Full-height trackpad side
            VStack(spacing: 8) {
                MultiTouchTrackpadView(
                    sensitivity: client.sensitivity,
                    scrollSpeed: client.scrollSpeed,
                    naturalScrolling: client.naturalScrolling,
                    onMove: { dx, dy in client.send(.move(dx: dx, dy: dy)) },
                    onLeftClick: {
                        triggerHaptic(.light)
                        client.send(.click(button: "left"))
                    },
                    onRightClick: {
                        triggerHaptic(.medium)
                        client.send(.click(button: "right"))
                    },
                    onScroll: { dx, dy in client.send(.scroll(dx: dx, dy: dy)) },
                    onFourFingerSwipe: { direction, dx, dy in
                        triggerHaptic(.medium)
                        client.send(.fourFingerSwipe(direction: direction, dx: dx, dy: dy))
                    }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )

                HStack(spacing: 8) {
                    Button("Left") { client.send(.click(button: "left")) }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    Button("Right") { client.send(.click(button: "right")) }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .frame(width: size.width * 0.52)

            // Full-height keyboard & command deck
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    shortcutPill("Esc", icon: "escape") { client.send(.key(name: "escape")) }
                    shortcutPill("Tab", icon: "arrow.right.to.line") { client.send(.key(name: "tab")) }
                    shortcutPill("Return", icon: "return") { client.send(.key(name: "return")) }
                    shortcutPill("Del", icon: "delete.left") { client.send(.key(name: "backspace")) }
                }

                HStack(spacing: 6) {
                    TextField("Type text to send...", text: $quickText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color(red: 0.078, green: 0.094, blue: 0.129))
                        .clipShape(RoundedRectangle(cornerRadius: 10))

                    Button {
                        let trimmed = quickText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        client.send(.text(value: trimmed))
                        quickText = ""
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.cyan)
                    }
                }

                // Always-open system keyboard dock in landscape
                LandscapeKeyboardPad(
                    onKey: { keyName in client.send(.key(name: keyName)) },
                    onCharacter: { char in client.send(.text(value: char)) }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: size.width * 0.44)
        }
        .padding(.top, 46)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func shortcutPill(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(red: 0.078, green: 0.094, blue: 0.129))
            .foregroundStyle(.white)
            .clipShape(Capsule())
        }
    }

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard client.hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    // MARK: - Connection Sheet
    private var connectSheetView: some View {
        NavigationStack {
            Form {
                Section("MacBook Air M4 Connection") {
                    TextField("Mac IP Address (e.g. 192.168.1.2)", text: $client.hostIP)
                        .keyboardType(.decimalPad)
                    TextField("Port (default 9090)", value: $client.port, format: .number)
                        .keyboardType(.numberPad)
                    Button(client.isConnected ? "Reconnect" : "Connect") {
                        client.connect()
                        showConnectSheet = false
                    }
                }

                Section("Discovered via Bonjour") {
                    if client.discoveredMacs.isEmpty {
                        Text("Searching for _happyremote._tcp on local Wi-Fi...")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(client.discoveredMacs) { mac in
                            Button(mac.name) {
                                client.port = mac.port
                                client.connect()
                                showConnectSheet = false
                            }
                        }
                    }
                }
            }
            .navigationTitle("Connect to Mac")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { showConnectSheet = false }
                }
            }
        }
    }
}

// MARK: - Multi-Touch Trackpad (1-Finger Move/Tap, 2-Finger Scroll/Right-Click, 4-Finger Swipe)
struct MultiTouchTrackpadView: UIViewRepresentable {
    var sensitivity: Double
    var scrollSpeed: Double
    var naturalScrolling: Bool
    var onMove: (Double, Double) -> Void
    var onLeftClick: () -> Void
    var onRightClick: () -> Void
    var onScroll: (Double, Double) -> Void
    var onFourFingerSwipe: (String, Double, Double) -> Void

    func makeUIView(context: Context) -> TrackpadUIView {
        let view = TrackpadUIView()
        view.coordinator = context.coordinator
        return view
    }

    func updateUIView(_ uiView: TrackpadUIView, context: Context) {
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject {
        var parent: MultiTouchTrackpadView
        var lastMovePoint: CGPoint?
        var lastScrollPoint: CGPoint?
        var fourFingerStart: CGPoint?
        var fourFingerTriggered = false

        init(_ parent: MultiTouchTrackpadView) {
            self.parent = parent
        }
    }

    final class TrackpadUIView: UIView {
        weak var coordinator: Coordinator?
        private var touchStartTime: TimeInterval = 0
        private var touchStartLocation: CGPoint = .zero
        private var maxTouchCount = 0
        private var totalMovedDistance: CGFloat = 0

        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = true
            backgroundColor = UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1.0)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let allTouches = event?.allTouches else { return }
            let activeTouches = allTouches.filter { $0.phase != .ended && $0.phase != .cancelled }
            maxTouchCount = max(maxTouchCount, activeTouches.count)

            if activeTouches.count == 1, let first = activeTouches.first {
                let pt = first.location(in: self)
                touchStartTime = CACurrentMediaTime()
                touchStartLocation = pt
                coordinator?.lastMovePoint = pt
                totalMovedDistance = 0
            } else if activeTouches.count == 2 {
                let pts = activeTouches.map { $0.location(in: self) }
                let avg = CGPoint(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2)
                coordinator?.lastScrollPoint = avg
                coordinator?.lastMovePoint = nil
            } else if activeTouches.count >= 4 {
                let pts = activeTouches.map { $0.location(in: self) }
                let avgX = pts.map(\.x).reduce(0, +) / CGFloat(pts.count)
                let avgY = pts.map(\.y).reduce(0, +) / CGFloat(pts.count)
                coordinator?.fourFingerStart = CGPoint(x: avgX, y: avgY)
                coordinator?.fourFingerTriggered = false
                coordinator?.lastMovePoint = nil
                coordinator?.lastScrollPoint = nil
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let allTouches = event?.allTouches else { return }
            let activeTouches = allTouches.filter { $0.phase != .ended && $0.phase != .cancelled }
            maxTouchCount = max(maxTouchCount, activeTouches.count)

            guard let coord = coordinator else { return }
            let parent = coord.parent

            if activeTouches.count >= 4, let start = coord.fourFingerStart, !coord.fourFingerTriggered {
                let pts = activeTouches.map { $0.location(in: self) }
                let avgX = pts.map(\.x).reduce(0, +) / CGFloat(pts.count)
                let avgY = pts.map(\.y).reduce(0, +) / CGFloat(pts.count)
                let dx = avgX - start.x
                let dy = avgY - start.y
                let threshold: CGFloat = 55

                if abs(dx) > threshold || abs(dy) > threshold {
                    coord.fourFingerTriggered = true
                    let direction: String
                    if abs(dx) > abs(dy) {
                        direction = dx > 0 ? "right" : "left"
                    } else {
                        direction = dy > 0 ? "down" : "up"
                    }
                    parent.onFourFingerSwipe(direction, Double(dx), Double(dy))
                }
                return
            }

            if activeTouches.count == 2 {
                let pts = activeTouches.map { $0.location(in: self) }
                let avg = CGPoint(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2)
                if let prev = coord.lastScrollPoint {
                    let dirMultiplier: Double = parent.naturalScrolling ? -1.0 : 1.0
                    let sdx = Double(avg.x - prev.x) * parent.scrollSpeed * dirMultiplier
                    let sdy = Double(avg.y - prev.y) * parent.scrollSpeed * dirMultiplier
                    if abs(sdx) > 0.2 || abs(sdy) > 0.2 {
                        parent.onScroll(sdx, sdy)
                    }
                }
                coord.lastScrollPoint = avg
                return
            }

            if activeTouches.count == 1, let first = activeTouches.first {
                let pt = first.location(in: self)
                if let prev = coord.lastMovePoint {
                    let rawDx = pt.x - prev.x
                    let rawDy = pt.y - prev.y
                    totalMovedDistance += hypot(rawDx, rawDy)
                    parent.onMove(Double(rawDx) * parent.sensitivity, Double(rawDy) * parent.sensitivity)
                }
                coord.lastMovePoint = pt
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            let elapsed = CACurrentMediaTime() - touchStartTime
            if elapsed < 0.22 && totalMovedDistance < 12, let coord = coordinator {
                if maxTouchCount == 1 {
                    coord.parent.onLeftClick()
                } else if maxTouchCount == 2 {
                    coord.parent.onRightClick()
                }
            }
            resetStateIfNoTouches(event)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            resetStateIfNoTouches(event)
        }

        private func resetStateIfNoTouches(_ event: UIEvent?) {
            let remaining = event?.allTouches?.filter { $0.phase != .ended && $0.phase != .cancelled }.count ?? 0
            if remaining == 0 {
                maxTouchCount = 0
                totalMovedDistance = 0
                coordinator?.lastMovePoint = nil
                coordinator?.lastScrollPoint = nil
                coordinator?.fourFingerStart = nil
                coordinator?.fourFingerTriggered = false
            }
        }
    }
}

// MARK: - Landscape Full-Screen Keyboard Pad
struct LandscapeKeyboardPad: View {
    var onKey: (String) -> Void
    var onCharacter: (String) -> Void

    private let rows: [[String]] = [
        ["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"],
        ["A", "S", "D", "F", "G", "H", "J", "K", "L"],
        ["Z", "X", "C", "V", "B", "N", "M"]
    ]

    var body: some View {
        VStack(spacing: 6) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(row, id: \.self) { letter in
                        Button {
                            onCharacter(letter.lowercased())
                        } label: {
                            Text(letter)
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color(red: 0.11, green: 0.13, blue: 0.18))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }

            HStack(spacing: 6) {
                Button("Space") { onCharacter(" ") }
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.11, green: 0.13, blue: 0.18))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                Button { onKey("left") } label: { Image(systemName: "arrow.left") }
                    .frame(width: 44, height: 34)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .foregroundStyle(.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                Button { onKey("up") } label: { Image(systemName: "arrow.up") }
                    .frame(width: 44, height: 34)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .foregroundStyle(.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                Button { onKey("down") } label: { Image(systemName: "arrow.down") }
                    .frame(width: 44, height: 34)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .foregroundStyle(.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                Button { onKey("right") } label: { Image(systemName: "arrow.right") }
                    .frame(width: 44, height: 34)
                    .background(Color(red: 0.08, green: 0.10, blue: 0.14))
                    .foregroundStyle(.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .frame(height: 36)
        }
    }
}
