extension X.API {
    // UNFROZEN: a record of an upload whose fields are still being designed.
    public struct Media: Sendable, Hashable {
        public let id: String
        public let key: String
        public let state: String?
        public let after: Int?
        public let reason: String?

        public init(
            id: String,
            key: String,
            state: String? = nil,
            after: Int? = nil,
            reason: String? = nil
        ) {
            self.id = id
            self.key = key
            self.state = state
            self.after = after
            self.reason = reason
        }
    }
}
