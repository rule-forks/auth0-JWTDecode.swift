import Foundation
import JWTDecode
import Testing

@Suite
struct `Nesting` {
    #if canImport(Darwin)
        static let deepest = 513
    #else
        static let deepest = 512
    #endif

    static func token(levels: Int) -> String {
        let claims = "{\"a\":" + String(repeating: "[", count: levels - 1) + String(repeating: "]", count: levels - 1) + "}"
        let part = Data(claims.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "\(part).\(part)."
    }

    @Test
    func `as deep as the original reads is read`() throws {
        #expect(try decode(jwt: Self.token(levels: Self.deepest)).claim(name: "a").rawValue != nil)
    }

    @Test
    func `the deepest claim is written again`() throws {
        let claim = try decode(jwt: Self.token(levels: Self.deepest)).claim(name: "a")
        #expect(claim.data?.count == 2 * (Self.deepest - 1))
    }

    @Test
    func `one level deeper is refused`() {
        #expect(throws: JWTDecodeError.self) { try decode(jwt: Self.token(levels: Self.deepest + 1)) }
    }
}
