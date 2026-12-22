// Only in builds made with Swift Package Manager; see SMCSensors.swift.
#if SWIFT_PACKAGE
import AppKit

/// The app's side of fan control: starts `FanHelper` as root, with the
/// administrator password macOS asks for, and tells it how fast the fans should
/// at least run. Main thread only.
///
/// Nothing is remembered between launches: every start of the app begins with
/// macOS in charge, and quitting returns to that.
final class FanControl {
    enum State { case off, asking, on }

    private(set) var state = State.off
    /// 0 leaves the fans to macOS; 1 is as fast as they go.
    private(set) var level = 0.0
    /// `state` changed; the text says why when the helper gave up by itself.
    var onChange: ((_ problem: String?) -> Void)?

    private var process: Process?
    private var listener: DispatchSourceRead?
    private var socketPath: String?
    private var helper: Int32 = -1
    private var sleepObservers: [NSObjectProtocol] = []

    /// Asks for the password. The answer arrives through `onChange`.
    func start() {
        guard state == .off, let program = Bundle.main.executablePath else { return }
        let path = NSTemporaryDirectory() + "maxcandela-fans-\(UUID().uuidString.prefix(8))"
        guard let listening = UnixSocket.listen(at: path) else {
            onChange?("The connection to the fan helper couldn't be made.")
            return
        }
        socketPath = path
        let source = DispatchSource.makeReadSource(fileDescriptor: listening, queue: .main)
        source.setEventHandler { [weak self] in self?.accept(from: listening) }
        source.setCancelHandler { close(listening) }
        source.resume()
        listener = source

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = Self.script + [program, path]
        let errors = Pipe()
        process.standardError = errors
        process.standardOutput = FileHandle.nullDevice
        process.terminationHandler = { [weak self] _ in
            let text = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            DispatchQueue.main.async { self?.ended(text) }
        }
        do {
            try process.run()
            self.process = process
            state = .asking
            onChange?(nil)
        } catch {
            tearDown()
            onChange?(error.localizedDescription)
        }
    }

    func set(_ level: Double) {
        self.level = min(max(level, 0), 1)
        send(Self.percent(self.level))
    }

    /// Closing the socket is what hands the fans back; see `FanHelper`.
    func stop() { tearDown() }

    // MARK: The helper

    /// The path and the socket go in as arguments and are quoted by
    /// AppleScript, so nothing in them can become part of the command.
    private static let script = [
        "-e", "on run argv",
        "-e", """
        do shell script (quoted form of item 1 of argv) & " \(FanHelper.argument) " & (quoted form of item 2 of argv) \
        with prompt "MaxCandela wants to control the fans. A slider then appears under System in its menu. Quitting MaxCandela hands the fans back to macOS." \
        with administrator privileges
        """,
        "-e", "end run",
    ]

    private func accept(from listening: Int32) {
        guard let connected = UnixSocket.accept(from: listening) else { return }
        // Only the helper runs as root; anything else found the socket by chance.
        guard UnixSocket.peerIsRoot(connected), helper < 0 else {
            close(connected)
            return
        }
        helper = connected
        stopListening()
        state = .on
        let center = NSWorkspace.shared.notificationCenter
        // Nobody would hear why a sleeping Mac's fans are running.
        sleepObservers = [
            center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in self?.send(0) },
            center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self else { return }
                self.send(Self.percent(self.level))
            },
        ]
        send(Self.percent(level))
        onChange?(nil)
    }

    private func send(_ percent: Int) {
        guard helper >= 0 else { return }
        let line = Array("\(percent)\n".utf8)
        _ = write(helper, line, line.count)
    }

    private func ended(_ errorText: String) {
        guard state != .off else { return }
        tearDown()
        onChange?(Self.problem(in: errorText))
    }

    private func stopListening() {
        listener?.cancel()
        listener = nil
        if let socketPath { unlink(socketPath) }
        socketPath = nil
    }

    private func tearDown() {
        stopListening()
        if helper >= 0 { close(helper) }
        helper = -1
        // Still waiting for the password: take the question off the screen.
        if state == .asking { process?.terminate() }
        process = nil
        sleepObservers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        sleepObservers = []
        level = 0
        state = .off
    }

    // MARK: Pure, unit-tested

    static func percent(_ level: Double) -> Int { Int((min(max(level, 0), 1) * 100).rounded()) }

    static func levelText(_ level: Double) -> String {
        let percent = percent(level)
        return percent < 1 ? "Auto" : "\(percent)%"
    }

    /// What went wrong, out of `osascript`'s "0:311: execution error: Reason.
    /// (1)", or nil when the user pressed Cancel (error -128).
    static func problem(in errorText: String) -> String? {
        let text = errorText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasSuffix("(-128)") { return nil }
        let reason = text.components(separatedBy: "execution error: ").last?
            .replacingOccurrences(of: #"\s*\(-?\d+\)$"#, with: "", options: .regularExpression) ?? ""
        return reason.isEmpty ? "The fan helper stopped." : reason
    }
}

/// The few socket calls the two sides share.
enum UnixSocket {
    static func listen(at path: String) -> Int32? {
        open(path) { Darwin.bind($0, $1, $2) == 0 && chmod(path, 0o600) == 0 && Darwin.listen($0, 1) == 0 }
    }

    static func connect(to path: String) -> Int32? {
        open(path) { Darwin.connect($0, $1, $2) == 0 }
    }

    static func accept(from listening: Int32) -> Int32? {
        let connected = Darwin.accept(listening, nil, nil)
        guard connected >= 0 else { return nil }
        prepare(connected)
        return connected
    }

    static func peerIsRoot(_ connected: Int32) -> Bool {
        var user = uid_t.max, group = gid_t.max
        return getpeereid(connected, &user, &group) == 0 && user == 0
    }

    private static func open(_ path: String, _ use: (Int32, UnsafePointer<sockaddr>, socklen_t) -> Bool) -> Int32? {
        var address = sockaddr_un()
        let name = Array(path.utf8)
        guard name.count < MemoryLayout.size(ofValue: address.sun_path) else { return nil }
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: name) }
        let made = socket(AF_UNIX, SOCK_STREAM, 0)
        guard made >= 0 else { return nil }
        prepare(made)
        let worked = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { use(made, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard worked else {
            close(made)
            return nil
        }
        return made
    }

    /// No signal when the other side is gone, and no copy in programs started
    /// from here: one would keep the fans held after the app quit.
    private static func prepare(_ descriptor: Int32) {
        var on: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        _ = fcntl(descriptor, F_SETFD, FD_CLOEXEC)
    }
}
#endif
