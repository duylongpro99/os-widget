import AppKit
import OSWidgetKit
import SwiftUI
import WidgetKit

/// The settings window, with a "Kết nối" tab for the Worker URL and the account this Mac is linked to, a
/// "Nhắc nhở" tab for the reminders defined on this Mac and a "Từ vựng" tab for the language vocab
/// meanings are shown in. Unlike the popup it activates the app, because the user opened it on purpose.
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
        let model = SettingsModel(
            config: environment.config,
            tokenStore: environment.tokenStore,
            store: environment.store,
            api: SyncWiring.makeAPIClient(config: environment.config, tokenStore: environment.tokenStore)
        )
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
        let vocab = NSTabViewItem(viewController: Self.hosting(VocabSettingsView(store: environment.store)))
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
    /// The gmail address typed to link this Mac. Editing it drops a code asked for another address.
    var email = "" {
        didSet {
            guard email != oldValue else { return }
            needsCode = false
            code = ""
        }
    }
    /// The sign-in code from a Mac already linked to `email`, asked for once the email turns out taken.
    var code = ""
    private(set) var needsCode = false
    private(set) var message: String?
    private(set) var isError = false
    /// The inline error of the account section.
    private(set) var accountError: String?
    private(set) var isBusy = false

    private let config: AppConfig
    private let tokenStore: KeychainTokenStore
    private let store: ItemStore
    private let api: APIClient

    init(config: AppConfig, tokenStore: KeychainTokenStore, store: ItemStore, api: APIClient) {
        self.config = config
        self.tokenStore = tokenStore
        self.store = store
        self.api = api
        workerURL = config.workerURL?.absoluteString ?? ""
    }

    /// The linked account, `nil` while this Mac is not linked or the server refused it.
    var account: Account? {
        store.account
    }

    func save() {
        let worker = workerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard worker.isEmpty || AppConfig.parseServerURL(worker) != nil else {
            return fail(Self.invalidWorkerURL)
        }
        config.workerURL = AppConfig.parseServerURL(worker)
        message = "Đã lưu."
        isError = false
    }

    /// Registers this Mac to the account of `email`, with `code` once the email is known to be taken.
    func link() async {
        guard !isBusy else { return }
        accountError = nil
        guard let workerURL = AppConfig.parseServerURL(self.workerURL) else {
            accountError = Self.invalidWorkerURL
            return
        }
        guard let email = Account.normalizeEmail(self.email) else {
            accountError = Self.invalidEmail
            return
        }
        var sentCode: String?
        if needsCode {
            let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count == 6, trimmed.allSatisfy({ $0.isASCII && $0.isNumber }) else {
                accountError = Self.invalidCode
                return
            }
            sentCode = trimmed
        }

        isBusy = true
        defer { isBusy = false }
        let request = RegisterRequest(email: email, deviceName: Host.current().localizedName ?? "Mac", code: sentCode)
        let response: RegisterResponse
        do {
            response = try await api.register(workerURL: workerURL, request: request)
        } catch {
            switch error {
            case .emailTaken: needsCode = true
            case .invalidEmail: accountError = Self.invalidEmail
            case .invalidCode: accountError = Self.invalidCode
            case .api(.network): accountError = Self.unreachable
            case .api(let failure): accountError = "Không liên kết được (\(Self.describe(failure)))."
            }
            return
        }
        do {
            try tokenStore.save(response.deviceToken)
        } catch {
            accountError = "Không lưu được token vào Keychain: \(error)"
            return
        }
        config.workerURL = workerURL
        config.storeSupabase(url: response.supabaseURL, publishableKey: response.supabasePublishableKey)
        // Items of whatever account this Mac followed before must not carry over.
        store.clearAccount()
        store.setAccount(response.account)
        self.email = ""
        SyncWiring.settingsChanged()
    }

    /// Unlinks this Mac: tells the server when it can (best effort), then forgets the token, the account
    /// and everything synced from it.
    func unlink() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        accountError = nil
        try? await api.unlinkDevice()
        do {
            try tokenStore.delete()
        } catch {
            accountError = "Không xoá được token khỏi Keychain: \(error)"
            return
        }
        store.clearAccount()
        SyncWiring.settingsChanged()
    }

    func showLoginCode() {
        LoginCodeWindowController.shared.show()
    }

    private func fail(_ text: String) {
        message = text
        isError = true
    }

    private static let invalidWorkerURL = "URL Worker phải là https://… (http chỉ dùng cho localhost)."
    private static let invalidEmail = "Gmail không hợp lệ. Chỉ nhận địa chỉ …@gmail.com."
    private static let invalidCode = "Mã không đúng hoặc đã hết hạn."
    private static let unreachable = "Không kết nối được máy chủ."

    private static func describe(_ error: APIError) -> String {
        switch error {
        case .status(let code), .throttled(let code, _): "lỗi \(code)"
        case .network: "mất kết nối"
        case .decoding: "phản hồi lạ"
        case .notConfigured: "chưa cấu hình"
        }
    }
}

struct SettingsView: View {
    @Bindable var model: SettingsModel

    var body: some View {
        Form {
            Section("Máy chủ") {
                TextField("URL Worker", text: $model.workerURL, prompt: Text("https://…workers.dev"))
                HStack {
                    if let message = model.message {
                        Text(message).foregroundStyle(model.isError ? .red : .secondary)
                    }
                    Spacer()
                    Button("Lưu", action: model.save)
                }
            }
            Section("Tài khoản") {
                if let account = model.account {
                    linked(account)
                } else {
                    notLinked
                }
                if let error = model.accountError {
                    Text(error).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(20)
        .frame(width: 460)
    }

    private func linked(_ account: Account) -> some View {
        Group {
            LabeledContent("Gmail", value: account.email ?? "—")
            HStack {
                Button("Mã đăng nhập web", action: model.showLoginCode)
                Spacer()
                Button("Huỷ liên kết", role: .destructive) {
                    Task { await model.unlink() }
                }
                .disabled(model.isBusy)
            }
        }
    }

    private var notLinked: some View {
        Group {
            TextField("Gmail", text: $model.email, prompt: Text("ban@gmail.com"))
            if model.needsCode {
                Text("Gmail này đã có tài khoản. Nhập mã từ máy Mac đã liên kết.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                TextField("Mã", text: $model.code, prompt: Text("6 chữ số"))
            }
            HStack {
                Spacer()
                if model.isBusy {
                    ProgressView().controlSize(.small)
                }
                Button("Liên kết máy này") {
                    Task { await model.link() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(model.isBusy)
            }
        }
    }
}

/// The language vocab meanings are shown in, kept on this Mac only. "Theo máy" follows the Mac's first
/// preferred language; the other choices are the languages the stored vocab items have translations
/// into. It applies at once to the list, the popup, the detail window and the widgets; an item without a
/// translation into it keeps its source meanings and English labels.
struct VocabSettingsView: View {
    let store: ItemStore
    @AppStorage(AppConfig.translationLangKey, store: AppConfig.sharedDefaults)
    private var translationLang = VocabDisplay.systemSetting

    /// Every language code the stored vocab items have a translation into, plus the current choice so the
    /// picker always shows it, sorted.
    private var languageCodes: [String] {
        var codes = Set(store.items.flatMap { item -> [String] in
            guard case .vocab(let vocab) = item.content else { return [] }
            return Array(vocab.translations.keys)
        })
        if translationLang != VocabDisplay.systemSetting { codes.insert(translationLang) }
        return codes.sorted()
    }

    var body: some View {
        Form {
            Picker("Ngôn ngữ dịch", selection: $translationLang) {
                Text("Theo máy").tag(VocabDisplay.systemSetting)
                ForEach(languageCodes, id: \.self) { code in
                    Text(verbatim: Locale.current.localizedString(forLanguageCode: code) ?? code).tag(code)
                }
            }
            Text("Nghĩa, ví dụ và tên các mục (Nghĩa, Ngữ cảnh, Đồng nghĩa…) dùng ngôn ngữ này. Từ chưa có bản dịch sang ngôn ngữ này hiện nghĩa gốc.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(width: 460)
        .onChange(of: translationLang) { WidgetCenter.shared.reloadAllTimelines() }
    }
}
