internal import Byte
internal import Foundation
internal import IETF_RFC_8259

// A claim is public as Foundation's values (`rawValue` and `body` are read with `as? Int`, `as? Double`
// or `as? Bool`), and rule.codes reads and writes JSON as its own values. These convert at the edge.

extension IETF.RFC.`8259`.Object {
    /// The members as Foundation's values. Of a name that repeats the last stands (RFC 7519, section 4).
    var foundation: [String: any Sendable] {
        var members: [String: any Sendable] = .init(minimumCapacity: self.count)
        for (name, value) in self {
            members[name] = value.foundation
        }
        return members
    }
}

extension IETF.RFC.`8259`.Value {
    var foundation: any Sendable {
        switch self {
        case .null: NSNull()
        case .bool(let bool): NSNumber(value: bool)
        case .number(let number): number.foundation
        case .string(let string): string
        case .array(let array): array.map(\.foundation)
        case .object(let object): object.foundation
        }
    }

    /// The JSON of a claim's value, or `nil` where it is none. A `JWT` of the caller's own may hold anything.
    init?(foundation value: Any) {
        switch value {
        case is NSNull:
            self = .null

        case let string as String:
            self = .string(string)

        case let array as [Any]:
            let elements = array.compactMap { Self(foundation: $0) }
            guard elements.count == array.count else { return nil }
            self = .array(.init(elements))

        case let object as [String: Any]:
            var members: [(key: String, value: Self)] = []
            for (name, value) in object {
                guard let value = Self(foundation: value) else { return nil }
                members.append((key: name, value: value))
            }
            self = .object(.init(members))

        case let number as NSNumber:
            self.init(number: number)

        default:
            return nil
        }
    }

    private init?(number: NSNumber) {
        if number.isBoolean {
            self = .bool(number.boolValue)
            return
        }
        switch unsafe String(cString: number.objCType) {
        case "f", "d":
            guard let value = IETF.RFC.`8259`.Number(number.doubleValue) else { return nil }
            self = .number(value)

        case "Q":
            self = .number(.init(number.uint64Value))

        default:
            self = .number(.init(number.int64Value))
        }
    }

    var data: Data {
        Data(IETF.RFC.`8259`.Encode.encode(self).map(\.underlying))
    }
}

extension IETF.RFC.`8259`.Number {
    var foundation: NSNumber {
        switch self.parsed {
        case .integer(let value): NSNumber(value: value)
        case .unsigned(let value): NSNumber(value: value)
        case .float(let value): self.decimal ?? NSNumber(value: value)
        }
    }

    /// A whole number too large for 64 bits, held as written, or `nil` for any other number.
    private var decimal: NSNumber? {
        let text = self.original.string
        guard !text.contains(where: { $0 == "." || $0 == "e" || $0 == "E" }) else { return nil }
        return NSDecimalNumber(string: text)
    }
}
