internal import Byte
internal import Foundation
internal import IETF_RFC_8259

private struct Reading {
    let names: [String]?
    let values: [IETF.RFC.`8259`.Value]
    var converted: [any Sendable] = []

    var next: IETF.RFC.`8259`.Value? {
        // A bare `nil` would be the JSON value null.
        converted.count < values.count ? values[converted.count] : .none
    }

    var foundation: (any Sendable)? {
        guard let names else { return converted }
        var members: [String: any Sendable] = .init(minimumCapacity: names.count)
        for (name, value) in zip(names, converted) {
            guard members.updateValue(value, forKey: name) == nil else { return nil }
        }
        return members
    }
}

private struct Writing {
    let names: [String]?
    let values: [Any]
    var converted: [IETF.RFC.`8259`.Value] = []

    var next: Any? {
        converted.count < values.count ? values[converted.count] : nil
    }

    var value: IETF.RFC.`8259`.Value {
        guard let names else { return .array(.init(converted)) }
        return .object(.init(zip(names, converted).map { (key: $0, value: $1) }))
    }
}

extension IETF.RFC.`8259`.Value {
    var foundation: (any Sendable)? {
        var open: [Reading] = []
        var value = self
        while true {
            var done: any Sendable
            switch value {
            case .null: done = NSNull()

            case .bool(let bool): done = NSNumber(value: bool)

            case .number(let number): done = number.foundation

            case .string(let string): done = string

            case .array(let array):
                let reading = Reading(names: nil, values: .init(array))
                if let first = reading.next {
                    open.append(reading)
                    value = first
                    continue
                }
                done = reading.converted

            case .object(let object):
                var names: [String] = []
                var values: [Self] = []
                for (name, member) in object {
                    names.append(name)
                    values.append(member)
                }
                let reading = Reading(names: names, values: values)
                if let first = reading.next {
                    open.append(reading)
                    value = first
                    continue
                }
                done = [String: any Sendable]()
            }
            while true {
                guard var reading = open.popLast() else { return done }
                reading.converted.append(done)
                if let next = reading.next {
                    open.append(reading)
                    value = next
                    break
                }
                guard let closed = reading.foundation else { return nil }
                done = closed
            }
        }
    }

    init?(foundation value: Any) {
        var open: [Writing] = []
        var value = value
        while true {
            var done: Self
            // Arrays and objects first: asking a nested one whether it is `NSNull` copies all of it.
            switch value {
            case let array as [Any]:
                let writing = Writing(names: nil, values: array)
                if let first = writing.next {
                    open.append(writing)
                    value = first
                    continue
                }
                done = writing.value

            case let object as [String: Any]:
                var names: [String] = []
                var values: [Any] = []
                for (name, member) in object {
                    names.append(name)
                    values.append(member)
                }
                let writing = Writing(names: names, values: values)
                if let first = writing.next {
                    open.append(writing)
                    value = first
                    continue
                }
                done = writing.value

            case is NSNull:
                done = .null

            case let string as String:
                done = .string(string)

            case let number as NSNumber:
                guard let converted = Self(number: number) else { return nil }
                done = converted

            default:
                return nil
            }
            while true {
                guard var writing = open.popLast() else {
                    self = done
                    return
                }
                writing.converted.append(done)
                if let next = writing.next {
                    open.append(writing)
                    value = next
                    break
                }
                done = writing.value
            }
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
