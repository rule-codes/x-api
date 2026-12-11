public import HTTP
public import HTTP_Client

extension X.API.Client {
    // UNFROZEN: a list of failures that grows with what the client checks.
    public enum Error: Swift.Error, Sendable, Equatable {
        case unreachable(HTTP.Client.Error)
        case refused(Refusal)
        case unreadable(String)
    }
}
