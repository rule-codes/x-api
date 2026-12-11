import Byte
import FIPS_180_4
import FIPS_180_4_Digest
public import HTTP
public import HTTP_Client
import IETF_RFC_4648
import IETF_RFC_8259
import IETF_RFC_9110

extension X.API {
    // UNFROZEN: a client gains settings, such as its host, beside its HTTP client and credential.
    public struct Client: Sendable {
        public let client: HTTP.Client
        public let credential: Credential

        public init(client: HTTP.Client, credential: Credential) {
            self.client = client
            self.credential = credential
        }
    }
}

extension X.API.Client {
    public static let consent = "https://x.com/i/oauth2/authorize"
    public static let host = "https://api.x.com"
    public static let api = host + "/2"
}

extension X.API.Client {
    public func consent(state: String, redirect: String, scopes: [String], verifier: String) -> String {
        Self.consent + "?"
            + Self.form([
                ("response_type", "code"), ("client_id", credential.id), ("redirect_uri", redirect),
                ("scope", scopes.joined(separator: " ")),
                ("state", state), ("code_challenge", Self.challenge(verifier)),
                ("code_challenge_method", "S256"),
            ])
    }

    public func token(code: String, redirect: String, verifier: String) async throws(Error) -> Token {
        try await token([
            ("code", code), ("grant_type", "authorization_code"), ("redirect_uri", redirect),
            ("code_verifier", verifier),
        ])
    }

    public func token(refreshing refresh: String) async throws(Error) -> Token {
        try await token([("refresh_token", refresh), ("grant_type", "refresh_token")])
    }

    func token(_ fields: [(String, String)]) async throws(Error) -> Token {
        let basic = Array((credential.id + ":" + credential.secret).utf8).map { Byte($0) }.base64
            .encoded()
        let answer = try accepted(
            try await answer(
                .post,
                Self.api + "/oauth2/token",
                authorization: "Basic " + basic,
                headers: [("Content-Type", "application/x-www-form-urlencoded")],
                content: Self.form(fields).utf8.map { Byte($0) }
            )
        )
        let members = try Self.members(answer.bytes)
        guard let access = members["access_token"]?.string else { throw .unreadable("access_token") }
        return Token(
            access: access,
            refresh: members["refresh_token"]?.string,
            lifetime: members["expires_in"]?.number?.int
        )
    }

    public func me(access: String) async throws(Error) -> X.API.User {
        let data = try Self.data(try accepted(try await get(Self.api + "/users/me", access: access)))
        guard let id = data["id"]?.string else { throw .unreadable("id") }
        return X.API.User(id: id, username: data["username"]?.string ?? id)
    }

    static func challenge(_ verifier: String) -> String {
        NIST.FIPS.`180`.`4`.SHA256.digest(Array(verifier.utf8).map { Byte($0) }).bytes.base64URL
            .encoded()
    }
}
