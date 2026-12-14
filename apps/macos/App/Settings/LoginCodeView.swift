import AppKit
import OSWidgetKit
import SwiftUI

/// The window that shows the web sign-in code. Each opening asks the server for a new code, so a code is
/// on screen only when the user asked for it; while the window stays open it is only brought forward.
@MainActor
final class LoginCodeWindowController {
    static let shared = LoginCodeWindowController()

    private var window: NSWindow?

    func show() {
        guard let api = SyncWiring.api else { return }
        if let window, window.isVisible {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let controller = NSHostingController(rootView: LoginCodeView(model: LoginCodeModel(api: api)))
        controller.sizingOptions = .preferredContentSize
        let window = self.window ?? NSWindow(contentViewController: controller)
        window.contentViewController = controller
        window.title = "Mã đăng nhập web"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        self.window = window
        // As for the settings window: the deprecated form still brings this agent app forward.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

@MainActor
@Observable
final class LoginCodeModel {
    private(set) var code: LoginCode?
    private(set) var error: String?
    private(set) var isLoading = false

    private let api: APIClient

    init(api: APIClient) {
        self.api = api
    }

    /// Asks for a new code; the server drops the previous one.
    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            code = try await api.loginCode()
            error = nil
        } catch {
            code = nil
            switch error {
            case .status(401), .notConfigured:
                self.error = "Máy này chưa liên kết hoặc đã bị huỷ liên kết"
                // A round meets the same refusal, so the sync status and the settings follow.
                if error == .status(401) { SyncWiring.retryNow() }
            case .network:
                self.error = "Không kết nối được máy chủ."
            case .status(let status), .throttled(let status, _):
                self.error = "Không lấy được mã (lỗi \(status))."
            case .decoding:
                self.error = "Không lấy được mã (phản hồi lạ)."
            }
        }
    }

    func copy(_ code: LoginCode) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code.code, forType: .string)
    }
}

/// The current sign-in code in large digits, the time left before it expires, a button to copy it and one
/// to ask for a new code.
struct LoginCodeView: View {
    let model: LoginCodeModel

    var body: some View {
        VStack(spacing: 14) {
            Text("Nhập gmail và mã này ở trang web để đăng nhập, hoặc ở máy Mac khác để liên kết máy đó.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            content
                .frame(minHeight: 90)
            HStack {
                Button("Sao chép") {
                    if let code = model.code { model.copy(code) }
                }
                .disabled(model.code.map { $0.expiresAt <= Date() } ?? true)
                Spacer()
                Button("Lấy mã mới") {
                    Task { await model.refresh() }
                }
                .disabled(model.isLoading)
            }
        }
        .padding(20)
        .frame(width: 360)
        .task { await model.refresh() }
    }

    @ViewBuilder
    private var content: some View {
        if let code = model.code {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = code.expiresAt.timeIntervalSince(context.date)
                VStack(spacing: 6) {
                    Text(verbatim: Self.spaced(code.code))
                        .font(.system(size: 44, weight: .semibold, design: .monospaced))
                        .foregroundStyle(remaining > 0 ? .primary : .tertiary)
                        .textSelection(.enabled)
                    Text(remaining > 0 ? "Hết hạn sau \(Self.countdown(remaining))" : "Mã đã hết hạn")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        } else if model.isLoading {
            ProgressView()
        } else if let error = model.error {
            Text(error)
                .foregroundStyle(.red)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "123 456": two groups of three, easier to read aloud and to type.
    private static func spaced(_ code: String) -> String {
        guard code.count == 6 else { return code }
        return "\(code.prefix(3)) \(code.suffix(3))"
    }

    /// "4:05".
    private static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
