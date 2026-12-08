extension X.API {
    /// An upload of media as X reports it: its id, its key, and its processing state when X is still at it or
    /// said how it ended (`pending`, `in_progress`, `succeeded`, `failed`), kept as given, with the seconds X asks
    /// to wait before asking again and the reason when it failed.
    @frozen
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
