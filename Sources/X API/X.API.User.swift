extension X.API {
    // UNFROZEN: a record of X that gains fields as the package reads more of an account.
    public struct User: Sendable, Hashable {
        public let id: String
        public let username: String

        public init(id: String, username: String) {
            self.id = id
            self.username = username
        }
    }
}
