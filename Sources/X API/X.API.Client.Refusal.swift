extension X.API.Client {
    // UNFROZEN: a problem detail also has a type and an instance, still to be read.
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
