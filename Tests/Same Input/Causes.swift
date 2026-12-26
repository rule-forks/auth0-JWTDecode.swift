import Foundation

extension Token {
    static let causes: [(name: String, without: (Token) -> Token)] = [
        // The causes are taken out in this order, and each needs what those above it leave.
        ("base64 padding", { $0.changingParts { String($0.reversed().drop { $0 == "=" }.reversed()) } }),
        ("the ordinary base64 alphabet", { $0.changingParts { String($0.map { $0 == "+" ? "-" : $0 == "/" ? "_" : $0 }) } }),
        ("a character outside base64", { $0.changingParts { String(String.UnicodeScalarView($0.unicodeScalars.filter(alphabet.contains))) } }),
        ("bytes that are not UTF-8", { $0.changingBytes { Data(String(decoding: inUTF8($0), as: UTF8.self).utf8) } }),
        ("a comma after the last member", { $0.changingText(withoutTrailingCommas) }),
        ("a byte-order mark that starts a string", { $0.changingText { $0.replacingOccurrences(of: "\"\u{FEFF}", with: "\"", options: .literal) } }),
        ("a name written twice", { $0.changingText(withoutRepeatedNames) }),
    ]

    private static let alphabet = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_+/=".unicodeScalars)

    /// The token with its header and claims changed, where it has the three parts that both packages ask for.
    private func changingParts(_ change: (String) -> String) -> Token {
        var parts = text.components(separatedBy: ".")
        guard parts.count == 3 else { return self }
        parts[0] = change(parts[0])
        parts[1] = change(parts[1])
        var token = self
        token.text = parts.joined(separator: ".")
        return token
    }

    /// Changes what a part holds. A part that the change leaves alone keeps its spelling.
    private func changingBytes(_ change: (Data) -> Data) -> Token {
        changingParts { part in
            var base64 = part.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            base64 += String(repeating: "=", count: (4 - base64.utf8.count % 4) % 4)
            guard let bytes = Data(base64Encoded: base64) else { return part }
            let changed = change(bytes)
            guard changed != bytes else { return part }
            return changed.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
    }

    private func changingText(_ change: (String) -> String) -> Token {
        changingBytes { bytes in
            guard let text = String(data: bytes, encoding: .utf8) else { return bytes }
            let changed = change(text)
            return changed.utf8.elementsEqual(text.utf8) ? bytes : Data(changed.utf8)
        }
    }

    private static func withoutTrailingCommas(_ json: String) -> String {
        var kept: [Unicode.Scalar] = []
        var (quoted, escaped) = (false, false)
        for scalar in json.unicodeScalars {
            if quoted {
                quoted = escaped || scalar != "\""
                escaped = !escaped && scalar == "\\"
            } else if scalar == "\"" {
                quoted = true
            } else if scalar == "}" || scalar == "]" {
                if let comma = kept.lastIndex(where: { !" \t\r\n".unicodeScalars.contains($0) }), kept[comma] == "," { kept.remove(at: comma) }
            }
            kept.append(scalar)
        }
        return String(String.UnicodeScalarView(kept))
    }

    /// The JSON with, of the members of an object that share a name, the last one alone.
    private static func withoutRepeatedNames(_ json: String) -> String {
        let scalars = Array(json.unicodeScalars)
        var index = 0

        /// Reads up to the bracket that closes, and gives what stands between its commas.
        func items() -> (items: [String], closing: String) {
            var found: [String] = []
            var item = String.UnicodeScalarView()
            while index < scalars.count {
                let scalar = scalars[index]
                index += 1
                switch scalar {
                case "\"":
                    item.append(scalar)
                    var escaped = false
                    while index < scalars.count {
                        let next = scalars[index]
                        index += 1
                        item.append(next)
                        if next == "\"", !escaped { break }
                        escaped = !escaped && next == "\\"
                    }

                case "{", "[":
                    let inner = items()
                    let kept = scalar == "{" ? lastOfEachName(inner.items) : inner.items
                    item.append(scalar)
                    item.append(contentsOf: kept.joined(separator: ",").unicodeScalars)
                    item.append(contentsOf: inner.closing.unicodeScalars)

                case "}", "]":
                    return (found + [String(item)], String(scalar))

                case ",":
                    found.append(String(item))
                    item = .init()

                default:
                    item.append(scalar)
                }
            }
            return (found + [String(item)], "")
        }

        let top = items()
        return top.items.joined(separator: ",") + top.closing
    }

    private static func lastOfEachName(_ members: [String]) -> [String] {
        var seen: Set<String> = []
        return members.reversed().filter { name(of: $0).map { seen.insert($0).inserted } ?? true }.reversed()
    }

    private static func name(of member: String) -> String? {
        guard let colon = member.range(of: "\":", options: .literal) else { return nil }
        let written = Data((member[..<colon.lowerBound] + "\"").utf8)
        return (try? JSONSerialization.jsonObject(with: written, options: .fragmentsAllowed)) as? String
    }

    private static func inUTF8(_ bytes: Data) -> Data {
        let start = [UInt8](bytes.prefix(4))
        let marked = start.starts(with: [0xFF, 0xFE]) || start.starts(with: [0xFE, 0xFF])
        guard start.count == 4, marked || start.contains(0) else { return bytes }
        let encoding: String.Encoding =
            if start == [0, 0, start[2], start[3]] {
                .utf32BigEndian
            } else if start == [start[0], start[1], 0, 0] {
                .utf32LittleEndian
            } else if marked {
                .utf16
            } else if start[0] == 0 {
                .utf16BigEndian
            } else {
                .utf16LittleEndian
            }
        return String(data: bytes, encoding: encoding).map { Data($0.utf8) } ?? bytes
    }
}
