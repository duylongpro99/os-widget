import Foundation

/// The friendly words at the top of the arrival popup: a short opener and a line that says what came.
public enum Greeting {
    /// The openers the popup rotates between.
    public static let openers = ["What's up!", "Yo!", "Ê!", "Hey!"]

    /// The line under the opener, by the kind of the newest item. An unknown kind gets a plain line so
    /// a kind this client does not know yet still greets.
    public static func line(for item: Item) -> String {
        switch item.content {
        case .notification: "\(item.source) có tin cho bạn"
        case .vocab: "Từ mới giờ này nè"
        case .generic: "\(item.source) vừa gửi báo cáo"
        case .unknown: "Có tin mới cho bạn"
        }
    }

    /// A random opener that differs from `previous`. A `previous` that is not one of `openers` leaves
    /// every opener possible.
    public static func opener(previous: String?, using generator: inout some RandomNumberGenerator) -> String {
        let choices = openers.filter { $0 != previous }
        return choices[Int(generator.next() % UInt64(choices.count))]
    }

    /// `opener(previous:using:)` with the system random source.
    public static func opener(previous: String?) -> String {
        var generator = SystemRandomNumberGenerator()
        return opener(previous: previous, using: &generator)
    }
}
