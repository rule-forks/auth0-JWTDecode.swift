# auth0-JWTDecode.swift

A fork of [auth0/JWTDecode.swift](https://github.com/auth0/JWTDecode.swift) 4.1.0: its API over rule.codes' packages. Not affiliated with auth0.

The original is the work of auth0, under the MIT licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-MIT`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

The API of [JWTDecode.swift](https://github.com/auth0/JWTDecode.swift) 4.1.0, over rule.codes' readers of base64url and JSON.

Each push runs the original's tests against it, compares the public API, and gives both packages the same tokens.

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

`rule codes fork input` gives both packages the same tokens, made from a seed by `Tests/Same Input`, and finds these differences and no other. In each the original reads what a standard does not allow, or reads a string otherwise than the token holds it.

- input `bytes that are not UTF-8`: refused here: a header and claims are UTF-8 (RFC 8259, section 8.1, and RFC 7515, section 5.2). The original's reader, Foundation's, reads UTF-16 and UTF-32, and on Apple platforms some bytes that no encoding allows.
- input `base64 padding`: refused here: RFC 7515, section 2, writes base64url without padding.
- input `the ordinary base64 alphabet`: `+` and `/` are refused here, for the same reason. The original reads them.
- input `a character outside base64`: a space, a line break or any other such character in a header or claims is refused here (RFC 7515, section 2). The original leaves it out and reads the rest.
- input `a comma after the last member`: refused here (RFC 8259). The original reads it.
- input `a byte-order mark that starts a string`: kept here, as the first character of the string (RFC 8259). The original drops it.
- input `a name written twice`: a header or claims in which an object writes a name twice are refused here (RFC 7515, section 4, and RFC 7519, section 4: refuse them or take the last one). The original reads them, and takes the first one on Apple platforms and the last one on Linux.
- input `another message`: where both packages refuse a token, one can say that a part is no base64url and the other that it holds no JSON.

## Tests

`Tests/JWTDecode Fork Tests` are this package's own. `Tests/Same Input` is the program that `rule codes fork input` builds over the original and over this package.

The original's tests are in `JWTDecodeTests`, with their expectations unchanged, and compile in the Swift 5 language mode, as in the original. Two places differ: `@retroactive`, which Swift ignores inside one package, is gone from a conformance in `JWTDecodeSpec.swift`, and `JWTHelper.swift` stops with `fatalError` where Linux has no `NSException`.

## Notice

The names, tests and code of JWTDecode.swift are Auth0's, under the MIT licence in `LICENSE-MIT`.

## License

- rule.codes' own code: the AGPL 3.0 only (`LICENSE`), or the [commercial licence](https://rule.codes/licence), which is not on sale yet.
- The original's code: the MIT licence (`LICENSE-MIT`).
