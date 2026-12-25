import Foundation

/// A token made from the seed: most of them well formed, the rest broken in one place or another.
struct Token {
    var text: String
    let choices: UInt64

    var shown: String { text.unicodeScalars.map { $0.value >= 32 && $0.value < 127 ? String($0) : "\\u{\(String($0.value, radix: 16))}" }.joined() }

    init(_ random: inout Random) {
        choices = random.next()
        var parts = [Self.part(&random, Self.header(&random)), Self.part(&random, Self.object(&random, depth: 0))]
        parts.append(random.pick(["", "signature", "c2ln", "a-b_c", "+/=", "é"]))
        if random.chance(5) { parts.remove(at: random.number(0...2)) }
        if random.chance(5) { parts.insert(random.pick(["", "x", "eyJ9"]), at: random.number(0...parts.count)) }
        text = parts.joined(separator: ".")
        if random.chance(2) { text = random.pick(["", ".", "..", "...", "a.b.c", "e30.e30.", "W10.W10.", "MQ.MQ."]) }
        if random.chance(10) { text = Self.broken(text, &random) }
    }

    /// The claims that the package names, and a few of the caller's own.
    static let names = ["exp", "iss", "sub", "aud", "iat", "nbf", "jti", "a", "b", "été", "a/b", ""]

    private static func header(_ random: inout Random) -> String {
        random.chance(70) ? #"{"alg":"HS256","typ":"JWT"}"# : object(&random, depth: 0)
    }

    private static func object(_ random: inout Random, depth: Int) -> String {
        let count = random.number(0...(depth > 2 ? 2 : 6))
        let members = (0..<count).map { _ in "\"\(random.pick(names))\":\(space(&random))\(value(&random, depth: depth + 1))" }
        return "{\(space(&random))\(members.joined(separator: ",\(space(&random))"))\(random.chance(2) ? "," : "")}"
    }

    private static func space(_ random: inout Random) -> String {
        random.chance(90) ? "" : random.pick([" ", "\n", "\r\n", "\t", "  "])
    }

    private static func value(_ random: inout Random, depth: Int) -> String {
        switch random.number(0...(depth > 3 ? 4 : 7)) {
        case 0:
            return random.pick(["true", "false", "null"])
        case 1, 2:
            return random.pick([
                "0", "1", "-1", "-0", "0.0", "1.0", "1.5", "-2.25", "1e3", "1E+2", "25e-1", "1000000000", "1300819380", "4000000000", "4000000000.5",
                "9007199254740993", "9223372036854775807", "-9223372036854775808", "9223372036854775808", "18446744073709551615", "18446744073709551616",
                "123456789012345678901234567890", "0.1234567890123456789", "1e308", "1e-400", "100000000000000000000.0",
            ])
        case 3, 4:
            let text = random.pick([
                "", "a", "a b", "1", "1.5", "1e3", "-7", "0x1F", " 1", "true", "nan", "inf", "1300819380", "été", "日本", "e\u{301}", "\u{1F600}",
                "a/b", #"a\/b"#, #"\""#, #"\\"#, #"\n\t\b\f\r"#, #"\u0000"#, #"\u00e9"#, #"\ud83d\ude00"#, "\u{2028}", "\u{FEFF}", "\u{7F}",
            ])
            return "\"\(text)\""
        case 5, 6:
            let elements = (0..<random.number(0...4)).map { _ in
                random.chance(60) ? "\"\(random.pick(["a", "b", "été", ""]))\"" : value(&random, depth: depth + 1)
            }
            return "[\(elements.joined(separator: ","))\(random.chance(2) ? "," : "")]"
        default:
            if random.chance(3) {
                let deep = random.pick([60, 500, 508, 509, 510, 511, 512, 513, 514, 600])
                return String(repeating: "[", count: deep) + String(repeating: "]", count: deep)
            }
            return object(&random, depth: depth)
        }
    }

    /// The bytes of a part as base64url without padding, and now and then as something else.
    private static func part(_ random: inout Random, _ json: String) -> String {
        var json = json
        if random.chance(6) { json = broken(json, &random) }
        if random.chance(2) { json = random.pick(["[]", "[1]", "1", "\"a\"", "null", "true", "", " ", "{", "}"]) }
        var bytes = Data(json.utf8)
        if random.chance(2) { bytes = Data([0xEF, 0xBB, 0xBF]) + bytes }
        if random.chance(2) {
            let encoding: String.Encoding = random.pick([.utf16LittleEndian, .utf16BigEndian, .utf16, .utf32LittleEndian, .utf32BigEndian])
            bytes = json.data(using: encoding) ?? bytes
        }
        if random.chance(1), !bytes.isEmpty { bytes[random.number(0...(bytes.count - 1))] = UInt8(random.number(0...255)) }
        var text = bytes.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        text = text.replacingOccurrences(of: "=", with: "")
        if random.chance(3) { text += String(repeating: "=", count: (4 - text.count % 4) % 4) }
        if random.chance(3) { text = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") }
        return text
    }

    private static func broken(_ text: String, _ random: inout Random) -> String {
        let pieces = [
            "a", "=", "+", "/", "-", "_", " ", "\n", "\t", "!", "*", "é", "\u{0}", "\"", "\\", ",", ":", "{", "}", "[", "]", ".", "0", "01", "+1", ".5",
            "NaN", "Infinity", "'", "//", "/* */", #"\x"#, #"\uD800"#, #"\uDC00"#, "\u{1}", "\u{301}", "\u{A0}", "\u{B}",
        ]
        var scalars = Array(text.unicodeScalars)
        let place = random.number(0...scalars.count)
        switch random.number(0...3) {
        case 0, 1: scalars.insert(contentsOf: Array(random.pick(pieces).unicodeScalars), at: place)
        case 2: scalars.removeSubrange(place..<min(scalars.count, place + random.number(1...3)))
        default: scalars.removeSubrange(place...)
        }
        var broken = String.UnicodeScalarView()
        broken.append(contentsOf: scalars)
        return String(broken)
    }
}
