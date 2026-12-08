public import Byte
import IETF_RFC_8259
import IETF_RFC_9110

extension X.API.Client {
    /// Begins an upload of `size` bytes of `type` (such as `video/mp4`) for a post, in `category` (`tweet_video`
    /// for a video). Gives the upload's id and key; nothing is sent yet.
    public func initialize(
        type: String,
        size: Int,
        category: String,
        access: String
    )
        async throws(Error) -> X.API.Media
    {
        let body: IETF.RFC.`8259`.Object = [
            "media_type": .string(type), "total_bytes": .number(.init(size)),
            "media_category": .string(category),
        ]
        return try Self.media(
            try Self.data(
                try accepted(
                    try await post(Self.api + "/media/upload/initialize", .object(body), access: access)
                )
            )
        )
    }

    /// Sends `bytes` as part `segment` of the upload `id`, counting from 0. A part is at most 8 MB.
    public func append(_ id: String, segment: Int, bytes: [Byte], access: String) async throws(Error) {
        let boundary = "x-api-part-\(segment)-\(bytes.count)"
        var body: [Byte] = []
        func line(_ text: String) { body += Array((text + "\r\n").utf8).map { Byte($0) } }
        line("--" + boundary)
        line(#"Content-Disposition: form-data; name="segment_index""#)
        line("")
        line("\(segment)")
        line("--" + boundary)
        line(#"Content-Disposition: form-data; name="media"; filename="part""#)
        line("Content-Type: application/octet-stream")
        line("")
        body += bytes
        line("")
        line("--" + boundary + "--")
        _ = try accepted(
            try await answer(
                .post,
                Self.api + "/media/upload/" + Self.escaped(id) + "/append",
                authorization: "Bearer " + access,
                headers: [("Content-Type", "multipart/form-data; boundary=" + boundary)],
                content: body
            )
        )
    }

    /// Ends the upload `id` once all its parts are sent. X may still be processing it: its state says so.
    public func finalize(_ id: String, access: String) async throws(Error) -> X.API.Media {
        try Self.media(
            try Self.data(
                try accepted(
                    try await post(
                        Self.api + "/media/upload/" + Self.escaped(id) + "/finalize",
                        nil,
                        access: access
                    )
                )
            )
        )
    }

    /// The upload `id` with its processing state.
    public func status(_ id: String, access: String) async throws(Error) -> X.API.Media {
        let query = Self.form([("command", "STATUS"), ("media_id", id)])
        return try Self.media(
            try Self.data(
                try accepted(try await get(Self.api + "/media/upload?" + query, access: access))
            )
        )
    }

    /// Posts `text` with the uploads `media` attached, and gives the post's id.
    public func post(
        _ text: String,
        media: [String] = [],
        access: String
    ) async throws(Error)
        -> String
    {
        var body: IETF.RFC.`8259`.Object = ["text": .string(text)]
        if !media.isEmpty {
            body["media"] = .object(["media_ids": .array(.init(media.map { .string($0) }))])
        }
        guard
            let id = try Self.data(
                try accepted(try await post(Self.api + "/tweets", .object(body), access: access))
            )["id"]?
            .string
        else {
            throw .unreadable("id")
        }
        return id
    }

    /// The account `user`'s own posts since `start` (RFC 3339), newest first, at most `count` (5 to 100).
    public func posts(
        of user: String,
        since start: String,
        count: Int = 10,
        access: String
    )
        async throws(Error) -> [X.API.Post]
    {
        let query = Self.form([
            ("start_time", start), ("max_results", "\(count)"), ("tweet.fields", "attachments"),
            ("exclude", "replies,retweets"),
        ])
        let members = try Self.members(
            try accepted(
                try await get(
                    Self.api + "/users/" + Self.escaped(user) + "/tweets?" + query,
                    access: access
                )
            ).bytes
        )
        return (members["data"]?.array ?? []).compactMap { value in
            guard let id = value["id"]?.string else { return nil }
            let keys = value["attachments"]?["media_keys"]?.array?.compactMap(\.string) ?? []
            return X.API.Post(id: id, text: value["text"]?.string ?? "", media: keys)
        }
    }

    static func media(_ data: IETF.RFC.`8259`.Object) throws(Error) -> X.API.Media {
        guard let id = data["id"]?.string ?? data["media_id_string"]?.string else {
            throw .unreadable("id")
        }
        let processing = data["processing_info"]?.object
        return X.API.Media(
            id: id,
            key: data["media_key"]?.string ?? "",
            state: processing?["state"]?.string,
            after: processing?["check_after_secs"]?.number?.int,
            reason: processing?["error"]?["message"]?.string ?? processing?["error"]?["name"]?.string
        )
    }
}
