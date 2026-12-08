import Byte
import HTTP
import HTTP_Client
import IETF_RFC_9110
import Synchronization
import Testing
import X_API

@Suite
struct `X.API.Client Tests` {
    struct Seen: Equatable {
        var method: String
        var address: String
        var authorization: String?
        var type: String?
        var body: String
    }

    typealias Reply = (part: String, status: Int, body: String)

    /// X as a list of answers: each request is recorded and gets the first answer left whose part its address holds.
    final class Wire: Sendable {
        let seen = Mutex<[Seen]>([])
        let answers: Mutex<[Reply]>

        init(_ answers: [Reply]) {
            self.answers = Mutex(answers)
        }

        var client: X.API.Client {
            let http = HTTP.Client { [self] request throws(HTTP.Client.Error) in
                let address = request.target.reference ?? ""
                func header(_ name: String) -> String? {
                    request.headers.first { $0.name.description.lowercased() == name }?.value.description
                }
                let body = String(decoding: (request.content ?? []).map(\.bitPattern), as: UTF8.self)
                seen.withLock {
                    $0.append(
                        Seen(
                            method: "\(request.method)",
                            address: address,
                            authorization: header("authorization"),
                            type: header("content-type"),
                            body: body
                        )
                    )
                }
                let answer = answers.withLock { answers -> Reply? in
                    guard let index = answers.firstIndex(where: { address.contains($0.part) }) else {
                        return nil
                    }
                    return answers.remove(at: index)
                }
                guard let answer else { throw .unreachable }
                return IETF.RFC.`9110`.Message.Response(
                    status: .init(answer.status),
                    headers: .init([]),
                    content: answer.body.utf8.map { Byte($0) }
                )
            }
            return X.API.Client(client: http, credential: .init(id: "app", secret: "invented"))
        }

        var all: [Seen] { seen.withLock { $0 } }
    }

    @Test
    func `the consent address asks for the scopes with a S256 challenge of the verifier`() {
        let address = Wire([]).client.consent(
            state: "s 1",
            redirect: "https://site.example/back",
            scopes: ["tweet.write", "offline.access"],
            verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        )
        #expect(
            address
                == "https://x.com/i/oauth2/authorize?response_type=code&client_id=app&redirect_uri=https%3A%2F%2Fsite.example%2Fback&scope=tweet.write%20offline.access&state=s%201&code_challenge=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM&code_challenge_method=S256"
        )
    }

    @Test
    func `a code and a refresh token are posted as forms with the app as Basic authorization`()
        async throws
    {
        let wire = Wire([
            (
                "oauth2/token", 200,
                #"{"token_type":"bearer","expires_in":7200,"access_token":"a1","refresh_token":"r1","scope":"tweet.write"}"#
            ),
            ("oauth2/token", 200, #"{"access_token":"a2","refresh_token":"r2","expires_in":7200}"#),
        ])
        #expect(
            try await wire.client.token(code: "c", redirect: "https://site.example/back", verifier: "v")
                == .init(access: "a1", refresh: "r1", lifetime: 7200)
        )
        #expect(
            try await wire.client.token(refreshing: "r1")
                == .init(access: "a2", refresh: "r2", lifetime: 7200)
        )
        #expect(
            wire.all.map(\.address) == [
                "https://api.x.com/2/oauth2/token", "https://api.x.com/2/oauth2/token",
            ]
        )
        #expect(
            wire.all.allSatisfy {
                $0.authorization == "Basic YXBwOmludmVudGVk"
                    && $0.type == "application/x-www-form-urlencoded"
            }
        )
        #expect(
            wire.all.map(\.body) == [
                "code=c&grant_type=authorization_code&redirect_uri=https%3A%2F%2Fsite.example%2Fback&code_verifier=v",
                "refresh_token=r1&grant_type=refresh_token",
            ]
        )
    }

    @Test
    func `a refused token gives X's error and its description`() async {
        let wire = Wire([
            (
                "oauth2/token", 400,
                #"{"error":"invalid_request","error_description":"Value passed for the token was invalid."}"#
            )
        ])
        await #expect(
            throws: X.API.Client.Error.refused(
                .init(
                    status: 400,
                    title: "invalid_request",
                    detail: "Value passed for the token was invalid."
                )
            )
        ) {
            try await wire.client.token(refreshing: "spent")
        }
    }

    @Test
    func `the signed-in account is read with the token as Bearer`() async throws {
        let wire = Wire([
            ("users/me", 200, #"{"data":{"id":"2244994945","name":"Lantern","username":"lantern"}}"#)
        ])
        #expect(try await wire.client.me(access: "a1") == .init(id: "2244994945", username: "lantern"))
        #expect(wire.all.first?.authorization == "Bearer a1")
    }

    @Test
    func `a video is uploaded in parts, finalized and read until X has processed it`() async throws {
        let wire = Wire([
            (
                "upload/initialize", 200,
                #"{"data":{"id":"77","media_key":"7_77","expires_after_secs":86400}}"#
            ),
            ("upload/77/append", 200, #"{"data":{"expires_at":1796086400}}"#),
            (
                "upload/77/finalize", 200,
                #"{"data":{"id":"77","media_key":"7_77","processing_info":{"state":"pending","check_after_secs":5}}}"#
            ),
            (
                "command=STATUS", 200,
                #"{"data":{"id":"77","media_key":"7_77","processing_info":{"state":"failed","error":{"name":"InvalidMedia","message":"Unsupported codec"}}}}"#
            ),
        ])
        let client = wire.client
        #expect(
            try await client.initialize(type: "video/mp4", size: 3, category: "tweet_video", access: "a")
                == .init(id: "77", key: "7_77")
        )
        try await client.append("77", segment: 0, bytes: [1, 2, 3].map { Byte($0) }, access: "a")
        #expect(
            try await client.finalize("77", access: "a")
                == .init(id: "77", key: "7_77", state: "pending", after: 5)
        )
        #expect(
            try await client.status("77", access: "a")
                == .init(id: "77", key: "7_77", state: "failed", reason: "Unsupported codec")
        )
        let seen = wire.all
        #expect(
            seen[0].type == "application/json"
                && seen[0].body.contains(#""media_category":"tweet_video""#)
                && seen[0].body.contains(#""total_bytes":3"#)
        )
        #expect(seen[1].type?.hasPrefix("multipart/form-data; boundary=") == true)
        #expect(
            seen[1].body.contains("name=\"segment_index\"\r\n\r\n0\r\n")
                && seen[1].body.contains("\u{1}\u{2}\u{3}\r\n")
        )
        #expect(seen[2].method == "\(IETF.RFC.`9110`.Method.post)" && seen[2].body.isEmpty)
        #expect(seen[3].address == "https://api.x.com/2/media/upload?command=STATUS&media_id=77")
    }

    @Test
    func `a post carries its text and media, and the account's own posts give their media keys`()
        async throws
    {
        let wire = Wire([
            ("/2/tweets", 201, #"{"data":{"id":"1445880548472328192","text":"A lantern."}}"#),
            (
                "/users/2244994945/tweets", 200,
                #"{"data":[{"id":"9","text":"A lantern. https://t.co/x","attachments":{"media_keys":["7_77"]}},{"id":"8","text":"Older"}],"meta":{"result_count":2}}"#
            ),
        ])
        #expect(
            try await wire.client.post("A lantern.", media: ["77"], access: "a") == "1445880548472328192"
        )
        #expect(wire.all[0].body == #"{"text":"A lantern.","media":{"media_ids":["77"]}}"#)
        let posts = try await wire.client.posts(
            of: "2244994945",
            since: "2026-12-09T17:00:00Z",
            access: "a"
        )
        #expect(
            posts == [
                .init(id: "9", text: "A lantern. https://t.co/x", media: ["7_77"]),
                .init(id: "8", text: "Older"),
            ]
        )
        #expect(posts[0].address == "https://x.com/i/status/9")
        #expect(
            wire.all[1].address.contains(
                "start_time=2026-12-09T17%3A00%3A00Z&max_results=10&tweet.fields=attachments"
            )
        )
    }

    @Test
    func `a refused post gives the problem's title and detail`() async {
        let wire = Wire([
            (
                "/2/tweets", 403,
                #"{"title":"Forbidden","detail":"You are not allowed to create a Tweet with duplicate content.","type":"about:blank","status":403}"#
            )
        ])
        await #expect(
            throws: X.API.Client.Error.refused(
                .init(
                    status: 403,
                    title: "Forbidden",
                    detail: "You are not allowed to create a Tweet with duplicate content."
                )
            )
        ) {
            try await wire.client.post("A lantern.", access: "a")
        }
    }
}
