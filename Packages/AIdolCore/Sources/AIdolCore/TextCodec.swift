import CoreFoundation
import Foundation

/// GBK / GB18030 text the nest scale actually sends. iOS and the Swift toolchain both
/// expose this through CoreFoundation (`kCFStringEncodingGB_18030_2000`), which is a
/// superset of GBK and decodes the firmware's two-byte Chinese the same way.
public enum GBK {
    public static let stringEncoding: String.Encoding = {
        let cf = CFStringEncoding(UInt32(truncatingIfNeeded: CFStringEncodings.GB_18030_2000.rawValue))
        let ns = CFStringConvertEncodingToNSStringEncoding(cf)
        return String.Encoding(rawValue: UInt(ns))
    }()

    /// How many bytes a character starting at `lead` needs. `nil` means the lead is not
    /// a GB18030 starter and should be consumed as a single (likely noise) byte.
    static func sequenceLength(lead: UInt8, second: UInt8?) -> Int {
        if lead <= 0x7F { return 1 }
        guard lead >= 0x81, lead <= 0xFE else { return 1 }
        if let second, (0x30...0x39).contains(second) { return 4 }
        return 2
    }
}

public enum HexError: Error, Equatable {
    case malformed
}

public enum HexCodec {
    public static func toHex(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
    }

    public static func fromHex(_ text: String) throws -> [UInt8] {
        let compact = text.filter { !$0.isWhitespace }
        guard !compact.isEmpty, compact.count % 2 == 0 else { throw HexError.malformed }
        var out: [UInt8] = []
        out.reserveCapacity(compact.count / 2)
        var index = compact.startIndex
        while index < compact.endIndex {
            let next = compact.index(index, offsetBy: 2)
            let pair = String(compact[index..<next])
            guard let byte = UInt8(pair, radix: 16) else { throw HexError.malformed }
            out.append(byte)
            index = next
        }
        return out
    }
}
