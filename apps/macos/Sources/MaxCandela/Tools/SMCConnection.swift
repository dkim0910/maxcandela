// Only in builds made with Swift Package Manager; see SMCSensors.swift.
#if SWIFT_PACKAGE
import Foundation
import IOKit

/// Reads and writes the SMC (the Mac's system management controller), which
/// holds the sensors and the fans. Reading needs no root; writing does.
///
/// Not thread-safe: each owner keeps its connection on one queue.
final class SMCConnection {
    /// The driver's request and reply, 80 bytes; the layout is the driver's.
    private struct Message {
        struct Version { var major: UInt8 = 0, minor: UInt8 = 0, build: UInt8 = 0, reserved: UInt8 = 0; var release: UInt16 = 0 }
        struct PowerLimit { var version: UInt16 = 0, length: UInt16 = 0; var cpu: UInt32 = 0, gpu: UInt32 = 0, memory: UInt32 = 0 }
        struct Info { var size: UInt32 = 0, type: UInt32 = 0; var attributes: UInt8 = 0 }
        var key: UInt32 = 0
        var version = Version()
        var powerLimit = PowerLimit()
        var info = Info()
        var padding: UInt16 = 0
        var result: UInt8 = 0, status: UInt8 = 0, command: UInt8 = 0
        var index: UInt32 = 0
        var bytes: (UInt64, UInt64, UInt64, UInt64) = (0, 0, 0, 0)
    }
    private enum Command { static let read: UInt8 = 5, write: UInt8 = 6, keyAtIndex: UInt8 = 8, info: UInt8 = 9 }

    private var connection: io_connect_t = 0

    /// nil where there is no SMC to talk to, or the sandbox refuses it.
    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
    }

    deinit { if connection != 0 { IOServiceClose(connection) } }

    static func code(_ name: String) -> UInt32 { name.utf8.reduce(0) { $0 << 8 | UInt32($1) } }

    /// Every key that `isWanted`. There are ~2,000 and each is a call, so this
    /// takes about a second.
    func keys(where isWanted: (UInt32) -> Bool) -> [UInt32] {
        let count = bytes(of: Self.code("#KEY"))?.reduce(UInt32(0)) { $0 << 8 | UInt32($1) } ?? 0
        return (0..<min(count, 10_000)).compactMap(key(at:)).filter(isWanted)
    }

    func bytes(of key: UInt32) -> [UInt8]? { read(key)?.bytes }

    /// A key holding a 32-bit float, as every sensor and fan on Apple silicon does.
    func value(of key: UInt32) -> Double? {
        guard let (type, bytes) = read(key), type == Self.code("flt "), bytes.count == 4 else { return nil }
        let value = Float(bitPattern: bytes.reversed().reduce(0) { $0 << 8 | UInt32($1) })
        return value.isFinite ? Double(value) : nil
    }

    /// False when refused, which is what anyone but root gets.
    func write(_ bytes: [UInt8], to key: UInt32) -> Bool {
        guard let info = info(of: key), Int(info.size) == bytes.count, bytes.count <= 32 else { return false }
        var message = Message()
        message.key = key
        message.info.size = info.size
        message.command = Command.write
        withUnsafeMutableBytes(of: &message.bytes) { $0.copyBytes(from: bytes) }
        return call(message) != nil
    }

    func write(_ value: Double, to key: UInt32) -> Bool {
        write(withUnsafeBytes(of: Float(value).bitPattern.littleEndian) { Array($0) }, to: key)
    }

    private func call(_ message: Message) -> Message? {
        var input = message, output = Message()
        var size = MemoryLayout<Message>.stride
        guard IOConnectCallStructMethod(connection, 2, &input, size, &output, &size) == KERN_SUCCESS,
              output.result == 0 else { return nil }
        return output
    }

    private func key(at index: UInt32) -> UInt32? {
        var message = Message()
        message.command = Command.keyAtIndex
        message.index = index
        return call(message)?.key
    }

    private func info(of key: UInt32) -> Message.Info? {
        var message = Message()
        message.key = key
        message.command = Command.info
        return call(message)?.info
    }

    private func read(_ key: UInt32) -> (type: UInt32, bytes: [UInt8])? {
        guard let info = info(of: key), info.size <= 32 else { return nil }
        var message = Message()
        message.key = key
        message.info.size = info.size
        message.command = Command.read
        guard let reply = call(message) else { return nil }
        return (info.type, withUnsafeBytes(of: reply.bytes) { Array($0.prefix(Int(info.size))) })
    }
}
#endif
