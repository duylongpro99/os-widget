import Foundation

/// The account this Mac is linked to, as `GET /me` or a registration reported it. Kept in the store so
/// the Realtime topic is known at launch. `email` is `nil` only for the owner's account before it is bound
/// to an address.
public struct Account: Codable, Sendable, Hashable {
    public var email: String?
    /// The secret per-account Realtime topic, without the `realtime:u:` prefix.
    public var signalTopic: String

    public init(email: String?, signalTopic: String) {
        self.email = email
        self.signalTopic = signalTopic
    }

    enum CodingKeys: String, CodingKey {
        case email
        case signalTopic = "signal_topic"
    }

    /// The rule the Worker applies to an account email: trimmed and lower-cased, a gmail address
    /// (`^[a-z0-9._%+-]+@gmail\.com$`) of at most 254 bytes. Returns the normalized address, or `nil`.
    public static func normalizeEmail(_ raw: String) -> String? {
        let email = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let suffix = "@gmail.com"
        guard email.hasSuffix(suffix), email.utf8.count <= maxEmailBytes else { return nil }
        let local = email.utf8.dropLast(suffix.utf8.count)
        guard !local.isEmpty, local.allSatisfy(isAllowedLocalByte) else { return nil }
        return email
    }

    /// Longest email the Worker accepts, in bytes.
    static let maxEmailBytes = 254

    private static func isAllowedLocalByte(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "0")...UInt8(ascii: "9"):
            true
        default:
            "._%+-".utf8.contains(byte)
        }
    }
}

/// The body of `POST /account/register`. `code` is the sign-in code from a Mac already linked to the
/// email, needed only when the email has an account.
public struct RegisterRequest: Encodable, Sendable, Hashable {
    public var email: String
    public var deviceName: String
    public var code: String?

    /// Longest device name the Worker accepts, in characters.
    public static let maxDeviceNameLength = 100

    public init(email: String, deviceName: String, code: String? = nil) {
        self.email = email
        self.deviceName = Self.cleanDeviceName(deviceName)
        self.code = code
    }

    enum CodingKeys: String, CodingKey {
        case email, code
        case deviceName = "device_name"
    }

    /// The name trimmed, without control characters and cut to the Worker's limit; "Mac" when nothing
    /// is left.
    static func cleanDeviceName(_ raw: String) -> String {
        let kept = String(String.UnicodeScalarView(raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }))
        let name = String(kept.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxDeviceNameLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Mac" : name
    }
}

/// The answer of `POST /account/register` (201).
public struct RegisterResponse: Decodable, Sendable, Hashable {
    public let deviceToken: String
    public let email: String
    public let signalTopic: String
    public let supabaseURL: String
    public let supabasePublishableKey: String

    enum CodingKeys: String, CodingKey {
        case email
        case deviceToken = "device_token"
        case signalTopic = "signal_topic"
        case supabaseURL = "supabase_url"
        case supabasePublishableKey = "supabase_publishable_key"
    }

    public var account: Account {
        Account(email: email, signalTopic: signalTopic)
    }
}

/// The answer of `GET /me`: the device's account, its timezone and where its Realtime signal comes from.
public struct MeResponse: Decodable, Sendable, Hashable {
    public let email: String?
    public let signalTopic: String
    /// The account's IANA timezone; `nil` from a server that does not send it.
    public let timezone: String?
    public let supabaseURL: String
    public let supabasePublishableKey: String

    enum CodingKeys: String, CodingKey {
        case email
        case signalTopic = "signal_topic"
        case timezone
        case supabaseURL = "supabase_url"
        case supabasePublishableKey = "supabase_publishable_key"
    }

    public var account: Account {
        Account(email: email, signalTopic: signalTopic)
    }
}

/// The answer of `POST /me/login-code`: a 6-digit code for web sign-in or for linking another Mac.
public struct LoginCode: Decodable, Sendable, Hashable {
    public let code: String
    public let expiresAt: Date

    public init(code: String, expiresAt: Date) {
        self.code = code
        self.expiresAt = expiresAt
    }

    enum CodingKeys: String, CodingKey {
        case code
        case expiresAt = "expires_at"
    }
}

/// Why registering this Mac failed.
public enum RegisterError: Error, Equatable, Sendable {
    /// 400 `invalid_email`: not a gmail address.
    case invalidEmail
    /// 409 `email_taken`: the email has an account; a code from one of its Macs is needed.
    case emailTaken
    /// 400 `invalid_code`: the code is wrong, used or expired.
    case invalidCode
    /// Any other failure.
    case api(APIError)
}
