import Foundation
import JWTDecode
import Testing

/// The token whose header and claims are one JSON object.
private func token(_ claims: String) -> String {
    let part = Data(claims.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    return "\(part).\(part)."
}

@Suite
struct `Number` {
    static let written = ["1.0", "-0", "1e3", "100000000000000000000.0", "0.1234567890123456789", "9007199254740993.0"]

    @Test(arguments: written)
    func `is cast as the value that Foundation reads is`(text: String) throws {
        let claim = try decode(jwt: token("{\"a\":\(text)}")).claim(name: "a")
        let read = try JSONSerialization.jsonObject(with: Data(text.utf8), options: .fragmentsAllowed)

        #expect(claim.rawValue as? Int == read as? Int)
        #expect(claim.rawValue as? Double == read as? Double)
        #expect((claim.rawValue as? NSNumber)?.stringValue == (read as? NSNumber)?.stringValue)
    }

    @Test(arguments: written)
    func `is written into the Data of a claim as Foundation writes it`(text: String) throws {
        let claim = try decode(jwt: token("{\"a\":[\(text)]}")).claim(name: "a")
        let read = try JSONSerialization.jsonObject(with: Data("[\(text)]".utf8))

        #expect(claim.data == (try JSONSerialization.data(withJSONObject: read)))
    }
}
