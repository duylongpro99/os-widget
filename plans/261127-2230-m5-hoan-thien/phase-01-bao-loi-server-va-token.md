---
phase: 1
title: "App báo lỗi server và token"
status: completed
priority: P1
effort: "4h"
dependencies: []
---

# Phase 1: App báo lỗi server và token

Client. MacBook, bắt đầu ngay. Chỉ sửa mã và test; cài lên máy thật ở Phase 6.

## Goal

Người dùng thấy ngay trên icon, menu và danh sách khi server không phản hồi hoặc token sai, thay vì app im lặng chỉ ghi log (roadmap Giai đoạn 5, gạch 3; architecture §9 "app báo rõ khi server không phản hồi").

## Context

- `Sync/APIClient.swift`: `APIError` (`notConfigured`, `network`, `status(Int)`, `decoding`), `isTemporary` (mạng, 408, 429, 5xx), `isAuthFailure` (401, 403).
- `Sync/SyncEngine.swift`: `handle(_:)` chỉ ghi `sync.auth_failed`, `sync.retry`, `sync.not_configured`, `sync.failed`; vòng thành công không báo gì ra ngoài. Hàng đợi dừng ở 401 và 403 (architecture §6).
- `Sync/Triggers.swift`: `SystemTriggers` có `NWPathMonitor`, biết máy có mạng hay không.
- `App/SyncWiring.swift` nối engine với app; `App/MenuBar/MenuBarController.swift` vẽ icon và dấu báo; `App/MenuBar/StatusMenu.swift` là menu chuột phải; `App/MenuBar/ItemListView.swift` là danh sách; `App/Settings/SettingsWindow.swift` là cửa sổ Cài đặt.
- Ngưỡng và câu chữ theo câu hỏi 7 của plan (D43 "A"). Circuit breaker và giới hạn tần suất (cũng D43) nằm ở Phase 7, mở sau phase này vì cùng sửa `SyncEngine.swift`; `SyncStatus` phải chừa chỗ để Phase 7 báo circuit mở như `serverUnreachable`.

## Requirements

1. `SyncStatus` (`Sendable`, `Equatable`) trong `OSWidgetKit`: `ok(lastSuccess: Date)`, `offline(lastSuccess: Date?)`, `serverUnreachable(since: Date, lastSuccess: Date?)`, `authFailed(code: Int)`, `notConfigured`. Một hàm thuần `SyncStatus.next(current:outcome:networkUp:now:)` quyết trạng thái mới từ kết quả một vòng, để test không cần mạng.
2. `serverUnreachable` chỉ khi lỗi tạm thời kéo dài từ ngưỡng (mặc định 120 giây, theo câu hỏi 7) và máy có mạng; dưới ngưỡng giữ trạng thái cũ. Máy không có mạng là `offline`, không phải lỗi server.
3. 401 hoặc 403 thành `authFailed` ngay ở vòng đó; về `ok` khi vòng sau thành công (sau khi đổi token, vòng sync chạy vì đổi cấu hình).
4. `SyncEngine` phát trạng thái qua một callback hoặc `AsyncStream` sau mỗi vòng, và ghi một dòng log `sync.status state=<ok|offline|server_unreachable|auth_failed|not_configured>` chỉ khi trạng thái đổi. Không ghi token, URL hay nội dung.
5. App: icon dùng biểu tượng cảnh báo khi `serverUnreachable` hoặc `authFailed` (dấu báo chưa đọc vẫn tính như cũ); dòng đầu menu chuột phải và một dải ở đầu danh sách ghi trạng thái theo câu chữ ở câu hỏi 7, kèm giờ thành công gần nhất; `authFailed` có nút "Mở Cài đặt…". `ok` không hiện gì thêm. Không mở popup vì lỗi.
6. Chuỗi hiển thị bằng tiếng Việt như phần còn lại của app.

## Files

- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/SyncStatus.swift`
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/SyncEngine.swift`
- Create: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/SyncStatusTests.swift`
- Modify: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/SyncEngineTests.swift`
- Modify: `apps/macos/App/SyncWiring.swift`, `apps/macos/App/MenuBar/MenuBarController.swift`, `apps/macos/App/MenuBar/StatusMenu.swift`, `apps/macos/App/MenuBar/ItemListView.swift`, `apps/macos/App/Settings/SettingsWindow.swift` (chỉ nếu cần mở từ nút)

## Steps

- [ ] `SyncStatus` và `next(current:outcome:networkUp:now:)`.
- [ ] `SyncEngine` tính kết quả mỗi vòng (thành công, `APIError`), gọi `next`, phát trạng thái, ghi `sync.status` khi đổi. Lấy trạng thái mạng từ `SystemTriggers` qua `SyncWiring` (không thêm `NWPathMonitor` thứ hai).
- [ ] App: icon, dòng menu, dải đầu danh sách, nút mở Cài đặt.
- [ ] Test `SyncStatusTests`: lỗi mạng 60 s rồi thành công thì không bao giờ `serverUnreachable`; lỗi 5xx 130 s khi có mạng thì `serverUnreachable`; mất mạng thì `offline`; 401 và 403 thì `authFailed` ngay; `authFailed` rồi thành công thì `ok`; `notConfigured`.
- [ ] Test `SyncEngineTests` với transport giả: 401 phát `authFailed` và log `sync.status state=auth_failed` đúng một lần qua hai vòng.

## Validation

- `cd apps/macos/OSWidgetKit && swift test` pass (188 cũ cộng test mới).
- `cd apps/macos && xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -derivedDataPath /tmp/oswidget-dd CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" build` thành công.
- `git grep -n "sync.status" apps/macos` chỉ ra dòng log mới; không dòng nào nội suy token hay URL.
- Kiểm trên app thật ở Phase 6.

## Risks

- Vòng sync thường xuyên đổi `offline`/`ok` khi Wi-Fi chập chờn làm icon nhấp nháy: `offline` không đổi icon, chỉ ghi ở menu.
- Máy vừa thức, mạng chưa lên, vòng đầu lỗi: ngưỡng 120 s tránh báo nhầm.
- Supabase tạm dừng project: Worker trả 502, đúng là `serverUnreachable`.

## Rollback

Revert commit; app quay về chỉ ghi log.
