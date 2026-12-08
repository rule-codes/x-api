extension X.API.Client {
    /// An answer outside 2xx: its status, and X's title and detail when it gave them. An OAuth error gives its
    /// `error` as the title and its `error_description` as the detail.
    @frozen
    public struct Refusal: Sendable, Hashable {
        public let status: Int
        public let title: String
        public let detail: String

        public init(status: Int, title: String = "", detail: String = "") {
            self.status = status
            self.title = title
            self.detail = detail
        }
    }
}
