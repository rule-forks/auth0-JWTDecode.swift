internal import Byte
internal import Foundation
internal import IETF_RFC_8259

extension IETF.RFC.`8259`.Object {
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
            guard number.doubleValue.isFinite,
                let text = try? JSONSerialization.data(withJSONObject: number, options: .fragmentsAllowed),
                let value = try? IETF.RFC.`8259`.Decode.parse(text.map { Byte($0) })
            else { return nil }
            self = value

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
        case .float(let value): self.asFoundationReads ?? NSNumber(value: value)
        }
    }

    private var asFoundationReads: NSNumber? {
        let text = Data(self.original.string.utf8)
        return (try? JSONSerialization.jsonObject(with: text, options: .fragmentsAllowed)) as? NSNumber
    }
}
