import JWTDecode

Same(
    make: Token.init,
    show: \.shown,
    causes: Token.causes,
    operations: [
        ("decode", { try Reading.parts(decode(jwt: $0.text)) }),
        ("read the claims", { try Reading.claims(decode(jwt: $0.text)) }),
        ("read the claims as Data", { try Reading.data(decode(jwt: $0.text)) }),
        ("decode the claims to Codable values", { try Reading.values(decode(jwt: $0.text)) }),
        ("read the claims of a JWT of one's own", { Reading.own($0.choices) }),
    ]
).run()
