/// Decides whether the app registers its login item at launch. Background Task Management keeps the
/// name and path of the bundle that registered, so after the bundle moves or is renamed the app
/// registers again, unless the user turned the login item off.
public enum LoginItemMigration {
    public enum Action: Equatable, Sendable {
        case none
        case registerFirstLaunch
        case reregister
    }

    /// - Parameters:
    ///   - configured: the first-launch registration already happened.
    ///   - storedPath: the bundle path at the last registration; nil for an install from before it was
    ///     recorded.
    ///   - currentPath: the bundle path of this launch.
    ///   - userChoice: the user's last menu choice; nil when they never made one.
    public static func action(
        configured: Bool, storedPath: String?, currentPath: String, userChoice: Bool?
    ) -> Action {
        guard configured else { return .registerFirstLaunch }
        if storedPath == currentPath { return .none }
        return userChoice == false ? .none : .reregister
    }
}
