extension X.API {
    // UNFROZEN: a record of X that gains fields as the package reads more of a post.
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
    public var address: String { "https://x.com/i/status/" + id }
}
