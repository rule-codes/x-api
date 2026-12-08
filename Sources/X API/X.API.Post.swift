extension X.API {
    /// A post on X: its id, its text as X keeps it, and the keys of the media attached to it.
    @frozen
    public struct Post: Sendable, Hashable {
        public let id: String
        public let text: String
        public let media: [String]

        public init(id: String, text: String = "", media: [String] = []) {
            self.id = id
            self.text = text
            self.media = media
        }
    }
}

extension X.API.Post {
    /// The address of the post on X; it holds for any account.
    public var address: String { "https://x.com/i/status/" + id }
}
