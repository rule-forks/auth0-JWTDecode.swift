# auth0-JWTDecode.swift

Building this package gives a work under the AGPL 3.0 (`LICENSE`) or under rule.codes' commercial licence, sold at https://rule.codes.

A fork of `auth0/JWTDecode.swift`. Not affiliated with `auth0`.

The API of [JWTDecode.swift](https://github.com/auth0/JWTDecode.swift) 4.1.0, over rule.codes' readers of base64url and JSON.

It is in preparation: the test that gives it and the original the same input is not written yet, and the original's tests are not yet checked against it on each push.

As with the original, a token is decoded and not verified: nothing here checks its signature.

| JWTDecode.swift's part | What gives it here |
|---|---|
| Base64url | [ietf-rfc-4648](https://github.com/rule-codes/ietf-rfc-4648) |
| The JSON of header and claims | [ietf-rfc-8259](https://github.com/rule-codes/ietf-rfc-8259), turned into Foundation's values |
| `JWT`, `Claim`, `JWTDecodeError` | JWTDecode.swift's code |

```swift
// The original
.package(url: "https://github.com/auth0/JWTDecode.swift", from: "4.1.0")
.product(name: "JWTDecode", package: "JWTDecode.swift")

// This fork
.package(url: "https://github.com/rule-forks/auth0-JWTDecode.swift", branch: "main")
.product(name: "JWTDecode", package: "auth0-JWTDecode.swift")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.iOS("27.0"), .macOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes. A target that takes the product by the name `"JWTDecode"` alone changes to `.product(…)` as above.

Where another dependency still takes the original, a SwiftPM mirror cannot put this fork in its place until rule.codes' packages have version tags.

It builds on Linux too, where the original does not.

## What differs from JWTDecode.swift 4.1.0

- A header or claims in base64 with padding, or in the ordinary alphabet with `+` and `/`, is refused: RFC 7515, section 2, writes them in base64url without padding. The original reads both.
- JSON with a comma after its last member is refused (RFC 8259), and so is JSON in UTF-16 (RFC 8259, section 8.1). The original's reader, Foundation's, reads both.

## Tests

The original's tests are in `JWTDecodeTests`, with their expectations unchanged, and compile in the Swift 5 language mode, as in the original. Two places differ: `@retroactive`, which Swift ignores inside one package, is gone from a conformance in `JWTDecodeSpec.swift`, and `JWTHelper.swift` stops with `fatalError` where Linux has no `NSException`.

## License

This package's own code is under AGPL 3.0 only, in `LICENSE`. rule.codes sells a commercial licence for it at https://rule.codes. The names, tests and code of JWTDecode.swift are Auth0's, under the MIT licence in `LICENSE-MIT`.
