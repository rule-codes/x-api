extension X.API.Client {
    // UNFROZEN: the token answer of OAuth 2.0 also has a scope and a type, still to be read.
    public struct Token: Sendable, Hashable {
        public let access: String
        public let refresh: String?
        public let lifetime: Int?

        public init(access: String, refresh: String? = nil, lifetime: Int? = nil) {
            self.access = access
            self.refresh = refresh
            self.lifetime = lifetime
        }
    }
}
