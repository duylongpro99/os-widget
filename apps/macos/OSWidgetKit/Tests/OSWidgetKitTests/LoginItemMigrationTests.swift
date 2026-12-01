import Testing

@testable import OSWidgetKit

/// When the app registers its login item again: on the first launch, and after its bundle moved so the
/// Background Task Management record carries the new name and path, unless the user turned it off.
struct LoginItemMigrationTests {
    private let current = "/Applications/What's up.app"
    private let old = "/Applications/OSWidget.app"

    @Test func notConfiguredRegistersOnFirstLaunch() {
        #expect(
            LoginItemMigration.action(configured: false, storedPath: nil, currentPath: current, userChoice: nil)
                == .registerFirstLaunch)
    }

    @Test func samePathDoesNothing() {
        #expect(
            LoginItemMigration.action(configured: true, storedPath: current, currentPath: current, userChoice: nil)
                == .none)
        #expect(
            LoginItemMigration.action(configured: true, storedPath: current, currentPath: current, userChoice: true)
                == .none)
    }

    @Test func installWithoutStoredPathReregisters() {
        #expect(
            LoginItemMigration.action(configured: true, storedPath: nil, currentPath: current, userChoice: nil)
                == .reregister)
    }

    @Test func movedBundleReregistersWhenChoiceIsOnOrUnknown() {
        #expect(
            LoginItemMigration.action(configured: true, storedPath: old, currentPath: current, userChoice: true)
                == .reregister)
        #expect(
            LoginItemMigration.action(configured: true, storedPath: old, currentPath: current, userChoice: nil)
                == .reregister)
    }

    @Test func movedBundleKeepsTheUsersOffChoice() {
        #expect(
            LoginItemMigration.action(configured: true, storedPath: old, currentPath: current, userChoice: false)
                == .none)
    }
}
