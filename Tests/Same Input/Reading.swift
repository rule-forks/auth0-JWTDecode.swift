import Foundation
import JWTDecode

/// A claim of the caller's own type: any JSON value.
indirect enum Value: Decodable {
    case null
    case bool(Bool)
    case integer(Int)
    case unsigned(UInt64)
    case double(Double)
    case string(String)
    case array([Value])
    case object([String: Value])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .integer(value)
        } else if let value = try? container.decode(UInt64.self) {
            self = .unsigned(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([Value].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: Value].self))
        }
    }

    var text: String {
        switch self {
        case .null: "null"
        case .bool(let value): "bool \(value)"
        case .integer(let value): "int \(value)"
        case .unsigned(let value): "unsigned \(value)"
        case .double(let value): "double \(value)"
        case .string(let value): Reading.quoted(value)
        case .array(let values): "[\(values.map(\.text).joined(separator: ", "))]"
        case .object(let members): "{\(Reading.sorted(members.keys).map { "\(Reading.quoted($0)): \(members[$0]?.text ?? "-")" }.joined(separator: ", "))}"
        }
    }
}

/// A JWT that the caller made, over values of the caller's own.
struct Own: JWT {
    let body: [String: any Sendable]
    var header: [String: any Sendable] { [:] }
    var signature: String? { nil }
    var string: String { "" }
    var expiresAt: Date? { nil }
    var issuer: String? { nil }
    var subject: String? { nil }
    var audience: [String]? { nil }
    var issuedAt: Date? { nil }
    var notBefore: Date? { nil }
    var identifier: String? { nil }
    var expired: Bool { false }
    func expires(in seconds: Int) -> Bool { false }
}

enum Reading {
    static func parts(_ jwt: any JWT) -> String {
        """
        string \(quoted(jwt.string))
        signature \(jwt.signature.map(quoted) ?? "-")
        header \(described(jwt.header))
        body \(described(jwt.body))
        """
    }

    static func claims(_ jwt: any JWT) -> String {
        var lines = names(jwt).map { "\(quoted($0)): \(fields(jwt.claim(name: $0))) | subscript \(jwt[$0].string.map(quoted) ?? "-")" }
        lines.append("expiresAt \(seconds(jwt.expiresAt))")
        lines.append("issuer \(jwt.issuer.map(quoted) ?? "-")")
        lines.append("subject \(jwt.subject.map(quoted) ?? "-")")
        lines.append("audience \(jwt.audience.map { $0.map(quoted).joined(separator: ",") } ?? "-")")
        lines.append("issuedAt \(seconds(jwt.issuedAt))")
        lines.append("notBefore \(seconds(jwt.notBefore))")
        lines.append("identifier \(jwt.identifier.map(quoted) ?? "-")")
        // Asked only where the answer does not depend on the day of the run.
        let expiry = jwt.expiresAt?.timeIntervalSince1970
        if expiry.map({ !($0 >= 1_500_000_000 && $0 <= 6_000_000_000) }) ?? true {
            lines.append("expired \(jwt.expired) \(jwt.expires(in: 0)) \(jwt.expires(in: -100)) \(jwt.expires(in: 3_000_000_000))")
        }
        return lines.joined(separator: "\n")
    }

    static func data(_ jwt: any JWT) -> String {
        names(jwt).map { "\(quoted($0)): \(serialized(jwt.claim(name: $0).data))" }.joined(separator: "\n")
    }

    static func values(_ jwt: any JWT) -> String {
        names(jwt).map { "\(quoted($0)): \(decoded(jwt.claim(name: $0)))" }.joined(separator: "\n")
    }

    static func own(_ seed: UInt64) -> String {
        var random = Random(seed: seed)
        let jwt = Own(body: ["a": value(&random, depth: 0), "b": value(&random, depth: 0)])
        return ["a", "b", "c"].map { name in
            let claim = jwt.claim(name: name)
            return "\(name): \(fields(claim)) | data \(serialized(claim.data)) | decoded \(decoded(claim))"
        }.joined(separator: "\n")
    }

    private static func value(_ random: inout Random, depth: Int) -> any Sendable {
        switch random.number(0...(depth > 2 ? 5 : 7)) {
        case 0: return random.chance(50)
        case 1: return random.pick([0, 1, -1, Int.max, Int.min])
        case 2: return random.pick([0.0, 1.0, 1.5, -2.25, 1e300, 4_000_000_000.5])
        case 3: return random.pick(["", "a", "1", "1.5", "true", "é", "a/b", "\"\\\n"])
        case 4: return NSNull()
        case 5: return random.pick([UInt64(0), 1, UInt64.max])
        case 6: return (0..<random.number(0...3)).map { _ in value(&random, depth: depth + 1) }
        default:
            var members: [String: any Sendable] = [:]
            for _ in 0..<random.number(0...3) { members[random.pick(Token.names)] = value(&random, depth: depth + 1) }
            return members
        }
    }

    private static func names(_ jwt: any JWT) -> [String] {
        sorted(Set(jwt.body.keys).union(["exp", "aud", "missing"]))
    }

    /// Strings are equal in Swift where their scalars are not, so the order is by scalars.
    static func sorted(_ names: some Sequence<String>) -> [String] {
        names.sorted { $0.unicodeScalars.lexicographicallyPrecedes($1.unicodeScalars) }
    }

    static func quoted(_ text: String) -> String {
        "\"\(text.unicodeScalars.map { $0.value >= 32 && $0.value < 127 && $0 != "\"" ? String($0) : "\\u{\(String($0.value, radix: 16))}" }.joined())\""
    }

    private static func seconds(_ date: Date?) -> String {
        date.map { "\($0.timeIntervalSince1970)" } ?? "-"
    }

    private static func fields(_ claim: Claim) -> String {
        // `integer` stops the process for a number that no `Int` holds, in both packages alike.
        let stops = claim.string == nil && claim.double.map { !($0 > -9.2e18 && $0 < 9.2e18) } ?? false
        let fields = [
            "raw \(claim.rawValue.map { described($0) } ?? "-")",
            "string \(claim.string.map(quoted) ?? "-")",
            "boolean \(claim.boolean.map { "\($0)" } ?? "-")",
            "double \(claim.double.map { "\($0)" } ?? "-")",
            "integer \(stops ? "stops" : claim.integer.map { "\($0)" } ?? "-")",
            "date \(seconds(claim.date))",
            "array \(claim.array.map { $0.map(quoted).joined(separator: ",") } ?? "-")",
        ]
        return fields.joined(separator: " | ")
    }

    /// A value as the casts that a caller writes see it.
    private static func described(_ value: Any) -> String {
        if value is NSNull { return "null" }
        if let string = value as? String { return quoted(string) }
        if let members = value as? [String: Any] {
            return "{\(sorted(members.keys).map { "\(quoted($0)): \(described(members[$0] as Any))" }.joined(separator: ", "))}"
        }
        if let elements = value as? [Any] { return "[\(elements.map(described).joined(separator: ", "))]" }
        let casts = [
            (value as? Bool).map { "Bool \($0)" },
            (value as? Int).map { "Int \($0)" },
            (value as? UInt64).map { "UInt64 \($0)" },
            (value as? Double).map { "Double \($0)" },
            (value as? NSNumber).map { "NSNumber \($0.stringValue)" },
        ]
        return "(\(casts.compactMap { $0 }.joined(separator: " ")))"
    }

    /// The order of members in `Claim.data` differs from one run to the next, in the original too, so what is
    /// compared is what the bytes say.
    private static func serialized(_ data: Data?) -> String {
        guard let data else { return "-" }
        do {
            return described(try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]))
        } catch {
            return "bytes that are no JSON"
        }
    }

    private static func decoded(_ claim: Claim) -> String {
        do {
            return try claim.decode(Value.self).text
        } catch let error as JWTDecodeError {
            return error.debugDescription
        } catch DecodingError.typeMismatch {
            return "typeMismatch"
        } catch DecodingError.dataCorrupted {
            return "dataCorrupted"
        } catch {
            return "another error"
        }
    }
}
