import Foundation
import JWTDecode
import Testing

@Suite
struct `Name` {
    @Test(arguments: [#"{"a":1,"a":2}"#, #"{"b":{"a":1,"a":1}}"#, #"{"b":[{"a":1,"a":2}]}"#])
    func `written twice in an object is refused`(claims: String) {
        let part = Data(claims.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        #expect(throws: JWTDecodeError.self) { try decode(jwt: "\(part).\(part).") }
    }
}
