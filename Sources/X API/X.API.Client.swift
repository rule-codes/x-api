import Byte
import FIPS_180_4
import FIPS_180_4_Digest
public import HTTP
public import HTTP_Client
import IETF_RFC_4648
import IETF_RFC_8259
import IETF_RFC_9110

extension X.API {
    /// The X API v2 for one X app, over an HTTP client. It keeps nothing between calls.
    @frozen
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
    /// The address where a person signs in with X and grants `scopes`; X sends them on to `redirect` with `state`
    /// and a code. The code is bound to `verifier` by its SHA-256 (PKCE, method S256), and only `verifier` takes it.
    public func consent(state: String, redirect: String, scopes: [String], verifier: String) -> String {
        Self.consent + "?"
            + Self.form([
                ("response_type", "code"), ("client_id", credential.id), ("redirect_uri", redirect),
                ("scope", scopes.joined(separator: " ")),
                ("state", state), ("code_challenge", Self.challenge(verifier)),
                ("code_challenge_method", "S256"),
            ])
    }

    /// The tokens for `code`, which X handed to `redirect`, with the `verifier` its consent named.
    public func token(code: String, redirect: String, verifier: String) async throws(Error) -> Token {
        try await token([
            ("code", code), ("grant_type", "authorization_code"), ("redirect_uri", redirect),
            ("code_verifier", verifier),
        ])
    }

    /// New tokens in place of the spent `refresh` token.
    public func token(refreshing refresh: String) async throws(Error) -> Token {
        try await token([("refresh_token", refresh), ("grant_type", "refresh_token")])
    }

    /// The token endpoint, with the app's id and secret as Basic authorization: a confidential client.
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

    /// The signed-in account.
    public func me(access: String) async throws(Error) -> X.API.User {
        let data = try Self.data(try accepted(try await get(Self.api + "/users/me", access: access)))
        guard let id = data["id"]?.string else { throw .unreadable("id") }
        return X.API.User(id: id, username: data["username"]?.string ?? id)
    }

    /// The PKCE challenge of `verifier`: its SHA-256 in base64url without padding.
    static func challenge(_ verifier: String) -> String {
        NIST.FIPS.`180`.`4`.SHA256.digest(Array(verifier.utf8).map { Byte($0) }).bytes.base64URL
            .encoded()
    }
}
