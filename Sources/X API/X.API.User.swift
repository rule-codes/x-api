extension X.API {
    /// An account on X: its id and its username.
    @frozen
    public struct User: Sendable, Hashable {
        public let id: String
        public let username: String

        public init(id: String, username: String) {
            self.id = id
            self.username = username
        }
    }
}
