import AppKit
import OSWidgetKit
import SwiftUI
import WidgetKit

/// The settings window, with a "Kết nối" tab for the server connection, a "Nhắc nhở" tab for the
/// reminders defined on this Mac and a "Từ vựng" tab for the language vocab meanings are shown in. Unlike the popup it activates the app, because the user opened it on
/// purpose.
@MainActor
final class SettingsWindowController {
    private let environment: AppEnvironment
    private var window: NSWindow?
    private var connectionTab: NSTabViewItem?

    init(env: AppEnvironment) {
        environment = env
    }

    func show() {
        let window: NSWindow
        if let existing = self.window {
            window = existing
            if !window.isVisible {
                // Reopening starts from the saved values: connection edits that were never saved, and the
                // last status message, are dropped with the old model. Reminders are saved as they change.
                connectionTab?.viewController = makeConnectionContent()
            }
        } else {
            window = makeWindow()
            self.window = window
        }
        // `activate()` is only a request that macOS may refuse while another app is in front; the app
        // then stays inactive and the window opens behind that app without keyboard focus. The
        // deprecated form still brings this agent app forward, so the window is on top and key.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeConnectionContent() -> NSViewController {
        let model = SettingsModel(config: environment.config, tokenStore: environment.tokenStore)
        return Self.hosting(SettingsView(model: model))
    }

    private func makeRemindersContent() -> NSViewController {
        Self.hosting(RemindersSettingsView(store: environment.reminders))
    }

    /// The window resizes to each tab's preferred size.
    private static func hosting(_ view: some View) -> NSViewController {
        let controller = NSHostingController(rootView: view)
        controller.sizingOptions = .preferredContentSize
        return controller
    }

    private func makeWindow() -> NSWindow {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        // The window keeps its own title instead of taking the selected tab's.
        tabs.canPropagateSelectedChildViewControllerTitle = false
        let connection = NSTabViewItem(viewController: makeConnectionContent())
        connection.label = "Kết nối"
        connection.image = NSImage(systemSymbolName: "network", accessibilityDescription: nil)
        let reminders = NSTabViewItem(viewController: makeRemindersContent())
        reminders.label = "Nhắc nhở"
        reminders.image = NSImage(systemSymbolName: "bell", accessibilityDescription: nil)
        let vocab = NSTabViewItem(viewController: Self.hosting(VocabSettingsView()))
        vocab.label = "Từ vựng"
        vocab.image = NSImage(systemSymbolName: "character.book.closed", accessibilityDescription: nil)
        tabs.addTabViewItem(connection)
        tabs.addTabViewItem(reminders)
        tabs.addTabViewItem(vocab)
        connectionTab = connection

        let window = NSWindow(contentViewController: tabs)
        window.title = "Cài đặt What's up"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}

@MainActor
@Observable
final class SettingsModel {
    var workerURL: String
    var token: String
    var supabaseURL: String
    var publishableKey: String
    private(set) var message: String?
    private(set) var isError = false

    private let config: AppConfig
    private let tokenStore: KeychainTokenStore

    init(config: AppConfig, tokenStore: KeychainTokenStore) {
        self.config = config
        self.tokenStore = tokenStore
        workerURL = config.workerURL?.absoluteString ?? ""
        supabaseURL = config.supabaseURL?.absoluteString ?? ""
        publishableKey = config.supabasePublishableKey ?? ""
        do {
            token = try tokenStore.read() ?? ""
        } catch {
            token = ""
            message = "Không đọc được token: \(error)"
            isError = true
        }
    }

    func save() {
        let worker = workerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let supabase = supabaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard worker.isEmpty || AppConfig.parseServerURL(worker) != nil else {
            return fail("URL Worker phải là https://… (http chỉ dùng cho localhost).")
        }
        guard supabase.isEmpty || AppConfig.parseServerURL(supabase) != nil else {
            return fail("URL Supabase phải là https://… (http chỉ dùng cho localhost).")
        }
        do {
            try tokenStore.save(token.trimmingCharacters(in: .whitespacesAndNewlines))
        } catch {
            return fail("Không lưu được token: \(error)")
        }
        config.workerURL = AppConfig.parseServerURL(worker)
        config.supabaseURL = AppConfig.parseServerURL(supabase)
        config.supabasePublishableKey = publishableKey
        message = "Đã lưu."
        isError = false
    }

    private func fail(_ text: String) {
        message = text
        isError = true
    }
}

struct SettingsView: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Form {
            TextField("URL Worker", text: $model.workerURL, prompt: Text("https://…workers.dev"))
            SecureField("Token client", text: $model.token)
            TextField("URL Supabase", text: $model.supabaseURL, prompt: Text("https://….supabase.co"))
            TextField("Khoá publishable", text: $model.publishableKey, prompt: Text("sb_publishable_…"))
            HStack {
                if let message = model.message {
                    Text(message).foregroundStyle(model.isError ? .red : .secondary)
                }
                Spacer()
                Button("Lưu", action: model.save).keyboardShortcut(.defaultAction)
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(20)
        .frame(width: 460)
    }
}

/// The language of vocab meanings. It applies at once to the list, the popup, the detail window and the
/// widgets; an item without a translation into it keeps its English meanings and English labels.
struct VocabSettingsView: View {
    @AppStorage(VocabLanguage.defaultsKey, store: VocabLanguage.defaults)
    private var language: VocabLanguage = .default

    var body: some View {
        Form {
            Picker("Ngôn ngữ dịch", selection: $language) {
                ForEach(VocabLanguage.allCases) { language in
                    Text(verbatim: language.name).tag(language)
                }
            }
            Text("Nghĩa, ví dụ và tên các mục (Nghĩa, Ngữ cảnh, Đồng nghĩa…) dùng ngôn ngữ này. Từ chưa có bản dịch sang ngôn ngữ này hiện bản gốc tiếng Anh.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(width: 460)
        .onChange(of: language) { WidgetCenter.shared.reloadAllTimelines() }
    }
}
