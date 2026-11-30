import Foundation

/// The link a widget tap sends to the app: `whatsup://item/<id>`. The id is one percent-encoded path
/// segment, so an id with a slash or other reserved character still round-trips.
public enum DeepLink {
    public static let scheme = "whatsup"
    private static let itemHost = "item"

    /// Every character a path segment may hold; the slash is left out so it is encoded.
    private static let segmentAllowed: CharacterSet = {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        return allowed
    }()

    public static func url(forItem id: String) -> URL {
        let segment = id.addingPercentEncoding(withAllowedCharacters: segmentAllowed) ?? ""
        return URL(string: "\(scheme)://\(itemHost)/\(segment)")!
    }

    /// The item id in an item link, or nil for any other URL: another scheme or host, extra path parts,
    /// a query, a fragment, credentials, a port or an empty id.
    public static func itemID(from url: URL) -> String? {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
            parts.scheme?.lowercased() == scheme,
            parts.host?.lowercased() == itemHost,
            parts.user == nil, parts.password == nil, parts.port == nil,
            parts.query == nil, parts.fragment == nil
        else { return nil }
        let path = parts.percentEncodedPath
        guard path.hasPrefix("/") else { return nil }
        let segment = path.dropFirst()
        guard !segment.isEmpty, !segment.contains("/"),
            let id = String(segment).removingPercentEncoding, !id.isEmpty
        else { return nil }
        return id
    }
}
