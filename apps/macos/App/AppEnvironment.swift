import OSWidgetKit

/// Shared objects handed to every part of the app: server settings, the Keychain token store, the
/// local item store, the reminders defined on this Mac and the clock that picks the current palette.
@MainActor
final class AppEnvironment {
    let config: AppConfig
    let tokenStore: KeychainTokenStore
    let store: ItemStore
    let reminders: ReminderStore
    let themeClock: ThemeClock

    init(config: AppConfig, tokenStore: KeychainTokenStore, store: ItemStore, reminders: ReminderStore, themeClock: ThemeClock) {
        self.config = config
        self.tokenStore = tokenStore
        self.store = store
        self.reminders = reminders
        self.themeClock = themeClock
    }

    static func live() -> AppEnvironment {
        AppEnvironment(
            config: AppConfig(),
            tokenStore: KeychainTokenStore(),
            store: .live(),
            reminders: .live(),
            themeClock: ThemeClock()
        )
    }
}
