internal import Byte
public import Foundation
internal import IETF_RFC_4648
internal import IETF_RFC_8259

public func decode(jwt: String) throws -> any JWT {
    return try DecodedJWT(jwt: jwt)
}

struct DecodedJWT: JWT {

    let header: [String: any Sendable]
    let body: [String: any Sendable]
    let signature: String?
    let string: String

    init(jwt: String) throws {
        let parts = jwt.components(separatedBy: ".")
        guard parts.count == 3 else {
            throw JWTDecodeError.invalidPartCount(jwt, parts.count)
        }

        self.header = try decodeJWTPart(parts[0])
        self.body = try decodeJWTPart(parts[1])
        self.signature = parts[2]
        self.string = jwt
    }

}

public struct Claim: Sendable {

    let value: (any Sendable)?

}

#if canImport(Darwin)
    private let foundationNesting = 513
#else
    private let foundationNesting = 512
#endif

private func decodeJWTPart(_ value: String) throws -> [String: any Sendable] {
    let strictness = IETF.RFC.`4648`.Strictness(rejectWhitespace: true, rejectNonzeroTrailingBits: false)
    guard let bytes = IETF.RFC.`4648`.Base64.URL.decode(value, strictness: strictness, padding: .omitted) else {
        throw JWTDecodeError.invalidBase64URL(value)
    }

    let marked = bytes.prefix(3).map(\.underlying) == [0xEF, 0xBB, 0xBF]
    let text = marked ? [Byte](bytes.dropFirst(3)) : bytes

    guard let json = try? IETF.RFC.`8259`.Decode.parse(text.span, limit: .init(UInt(foundationNesting))), json.object != nil, let object = json.foundation as? [String: any Sendable] else {
        throw JWTDecodeError.invalidJSON(value)
    }

    return object
}

extension DecodedJWT {

    var expiresAt: Date? { return claim(name: "exp").date }
    var issuer: String? { return claim(name: "iss").string }
    var subject: String? { return claim(name: "sub").string }
    var audience: [String]? { return claim(name: "aud").array }
    var issuedAt: Date? { return claim(name: "iat").date }
    var notBefore: Date? { return claim(name: "nbf").date }
    var identifier: String? { return claim(name: "jti").string }

    var expired: Bool {
        return self.expires(before: Date())
    }

    func expires(in seconds: Int) -> Bool {
        let expireDate = Date(timeIntervalSinceNow: TimeInterval(seconds))
        return self.expires(before: expireDate)
    }

    func expires(before expireDate: Date) -> Bool {
        guard let date = self.expiresAt else {
            return false
        }

        return date.compare(expireDate) != ComparisonResult.orderedDescending
    }
}

extension Claim {

    public var rawValue: (any Sendable)? {
        return self.value
    }

    public var string: String? {
        return self.value as? String
    }

    public var boolean: Bool? {
        guard let number = self.value as? NSNumber, number.isBoolean else { return nil }
        return number.boolValue
    }

    public var double: Double? {
        var double: Double?
        if let string = self.string {
            double = Double(string)
        } else if self.boolean == nil {
            double = self.value as? Double
        }
        return double
    }

    public var integer: Int? {
        var integer: Int?
        if let string = self.string {
            integer = Int(string)
        } else if let double = self.double {
            integer = Int(double)
        } else if self.boolean == nil {
            integer = self.value as? Int
        }
        return integer
    }

    public var date: Date? {
        guard let timestamp: TimeInterval = self.double else { return nil }
        return Date(timeIntervalSince1970: timestamp)
    }

    public var array: [String]? {
        if let array = self.value as? [String] {
            return array
        }
        if let value = self.string {
            return [value]
        }
        return nil
    }

    public var data: Data? {
        guard let value = self.value else { return nil }
        guard value is [Any] || value is [String: Any] else {
            return nil
        }
        return IETF.RFC.`8259`.Value(foundation: value)?.data
    }

    public func decode<T: Decodable>(_ type: T.Type, using decoder: JSONDecoder = JSONDecoder()) throws -> T {
        guard let value = self.value else {
            throw JWTDecodeError.claimDecodingFailed("Claim not found or has nil value")
        }
        guard value is [Any] || value is [String: Any] else {
            throw JWTDecodeError.claimDecodingFailed("Claim value must be an object or array. Use .string, .integer, .boolean, etc. for primitive values")
        }
        guard let data = IETF.RFC.`8259`.Value(foundation: value)?.data else {
            throw JWTDecodeError.claimDecodingFailed("Failed to serialize claim value to JSON data")
        }
        return try decoder.decode(type, from: data)
    }
}
