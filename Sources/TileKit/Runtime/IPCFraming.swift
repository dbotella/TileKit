import Foundation

/// Length-prefixed JSON framing (4-byte big-endian length + UTF-8 payload).
public enum IPCFraming {
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(value)
        var length = UInt32(payload.count).bigEndian
        var data = Data(bytes: &length, count: 4)
        data.append(payload)
        return data
    }

    public static func decode<T: Decodable>(_ type: T.Type, from buffer: inout Data) throws -> T? {
        guard buffer.count >= 4 else { return nil }
        let length = Int(buffer.prefix(4).withUnsafeBytes { $0.load(as: UInt32.self).bigEndian })
        guard length >= 0, buffer.count >= 4 + length else { return nil }
        let payload = buffer.subdata(in: 4..<(4 + length))
        buffer.removeSubrange(0..<(4 + length))
        return try JSONDecoder().decode(type, from: payload)
    }
}
