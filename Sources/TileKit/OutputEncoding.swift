import Foundation

public enum OutputEncoding {
    public static func jsonString<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(value)
        guard let string = String(data: data, encoding: .utf8) else {
            throw OutputEncodingError.utf8ConversionFailed
        }
        return string
    }
}

public enum OutputEncodingError: Error {
    case utf8ConversionFailed
}
