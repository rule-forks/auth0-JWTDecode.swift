import Foundation
import JWTDecode
import Testing

@Suite
struct `Encoding` {
    @Test
    func `claims with a byte that no UTF-8 text holds are refused`() {
        let part = (Data("{\"a\":\"".utf8) + Data([0xA9]) + Data("\"}".utf8)).base64EncodedString().replacingOccurrences(of: "=", with: "")

        #expect(throws: JWTDecodeError.self) { try decode(jwt: "\(part).\(part).") }
    }
}
