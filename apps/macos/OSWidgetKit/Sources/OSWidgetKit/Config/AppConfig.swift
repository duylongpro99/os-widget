import Foundation

/// Server settings: the Worker URL the user enters in the settings window, and the Supabase URL and
/// publishable key the Worker reports from `GET /me` or a registration. They live in the app's
/// `UserDefaults`; the device token does not (see `KeychainTokenStore`). Setting a value to `nil` removes it.
///
/// Preferences the widgets also read, such as the translation language, live in the App Group's
/// `UserDefaults` instead (`sharedDefaults`).
public struct AppConfig: @unchecked Sendable {
    enum Key {
        static let workerURL = "workerURL"
        static let supabaseURL = "supabaseURL"
        static let supabasePublishableKey = "supabasePublishableKey"
    }

    /// The key of the translation language in `sharedDefaults`: `VocabDisplay.systemSetting` or a
    /// language code such as `vi`.
    public static let translationLangKey = "translation_lang"

    /// The defaults shared with the widgets, or the process's own when there is no App Group (tests,
    /// previews).
    // UserDefaults is documented as thread-safe.
    nonisolated(unsafe) public static let sharedDefaults: UserDefaults = {
        if let groupID = Bundle.main.object(forInfoDictionaryKey: StoreLocation.appGroupInfoKey) as? String,
           !groupID.isEmpty, !groupID.hasPrefix("$("),
           let shared = UserDefaults(suiteName: groupID) {
            return shared
        }
        return .standard
    }()

    private let defaults: UserDefaults
    private let shared: UserDefaults

    public init(defaults: UserDefaults = .standard, shared: UserDefaults = AppConfig.sharedDefaults) {
        self.defaults = defaults
        self.shared = shared
    }

    /// The language vocab meanings are shown in, chosen in Settings and kept on this Mac only:
    /// `VocabDisplay.systemSetting` (the default, also for a missing or blank value) or a language code.
    /// Settings writes it through `@AppStorage` on `translationLangKey`, so every view reading it redraws.
    public var translationLang: String {
        let value = shared.string(forKey: Self.translationLangKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value, !value.isEmpty else { return VocabDisplay.systemSetting }
        return value
    }

    public var workerURL: URL? {
        get { url(forKey: Key.workerURL) }
        nonmutating set { set(newValue?.absoluteString, forKey: Key.workerURL) }
    }

    public var supabaseURL: URL? {
        get { url(forKey: Key.supabaseURL) }
        nonmutating set { set(newValue?.absoluteString, forKey: Key.supabaseURL) }
    }

    public var supabasePublishableKey: String? {
        get { string(forKey: Key.supabasePublishableKey) }
        nonmutating set { set(newValue, forKey: Key.supabasePublishableKey) }
    }

    /// True when every value the sync engine needs from `UserDefaults` is present.
    public var isComplete: Bool {
        workerURL != nil && supabaseURL != nil && supabasePublishableKey != nil
    }

    /// Stores the Supabase URL and publishable key the Worker reported, leaving `UserDefaults` untouched
    /// when they did not change, so no needless change notification goes out. A value that is not a
    /// usable server URL, or an empty key, is ignored.
    public func storeSupabase(url: String, publishableKey: String) {
        if let parsed = Self.parseServerURL(url), parsed != supabaseURL {
            supabaseURL = parsed
        }
        let key = publishableKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty, key != supabasePublishableKey {
            supabasePublishableKey = key
        }
    }

    /// Parses a URL typed by the user. Only `https` URLs with a host are accepted, plus `http` to this
    /// machine for a local server: the client token is sent to this URL and must not cross the network
    /// in clear text.
    public static func parseServerURL(_ text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              let host = url.host()?.lowercased(), !host.isEmpty
        else { return nil }
        switch scheme {
        case "https":
            return url
        case "http":
            return loopbackHosts.contains(host) ? url : nil
        default:
            return nil
        }
    }

    private static let loopbackHosts: Set<String> = ["localhost", "127.0.0.1", "::1"]

    private func string(forKey key: String) -> String? {
        guard let value = defaults.string(forKey: key), !value.isEmpty else { return nil }
        return value
    }

    private func url(forKey key: String) -> URL? {
        string(forKey: key).flatMap(URL.init(string:))
    }

    private func set(_ value: String?, forKey key: String) {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty {
            defaults.set(trimmed, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}
