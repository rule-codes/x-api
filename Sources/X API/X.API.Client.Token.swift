extension X.API.Client {
    /// An access token, the refresh token that comes with it when X gave one, and the seconds the access token
    /// lasts when X said. X gives a new refresh token with every refresh; the one it replaces is spent.
    @frozen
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
