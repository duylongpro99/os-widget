import AppKit
import OSWidgetKit
import SwiftUI

/// The larger window that shows one item at a time. There is one window; opening it again reuses it and
/// shows the item that was asked for. It activates the app, because the user opened it on purpose, and it
/// closes on Esc.
@MainActor
final class DetailWindowController: NSObject, NSWindowDelegate {
    static let title = "What's up"
    static let frameAutosaveName = "WhatsUpDetailWindow"
    static let defaultSize = NSSize(width: 900, height: 620)

    private let environment: AppEnvironment
    private let model: DetailWindowModel
    private var window: NSWindow?

    init(env: AppEnvironment) {
        environment = env
        model = DetailWindowModel(store: env.store)
        super.init()
    }

    /// Shows the window on the item with this id, or on the newest item when it is not listed.
    func show(itemID: String) {
        let window = self.window ?? makeWindow()
        self.window = window
        model.show(itemID)
        // `activate()` may be refused while another app is in front, which would leave the window behind
        // it without keyboard focus; the deprecated form still brings this agent app forward.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        model.clear()
    }

    private func makeWindow() -> NSWindow {
        let content = NSHostingController(
            rootView: DetailWindowView(store: environment.store, model: model, close: { [weak self] in
                self?.window?.close()
            })
            .environment(environment.themeClock)
        )
        // The hosting controller would otherwise size the window to its content on every layout.
        content.sizingOptions = []
        let window = DetailWindow(contentViewController: content)
        window.title = Self.title
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 640, height: 420)
        window.setContentSize(Self.defaultSize)
        window.delegate = self
        // A saved frame wins; the first launch has none and centres the window. `setFrameAutosaveName`
        // only reports whether the name was taken, so ask for the saved frame first.
        let restored = window.setFrameUsingName(Self.frameAutosaveName)
        window.setFrameAutosaveName(Self.frameAutosaveName)
        if !restored {
            window.center()
        }
        return window
    }
}

/// A window that closes on Esc.
private final class DetailWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) {
        close()
    }
}
