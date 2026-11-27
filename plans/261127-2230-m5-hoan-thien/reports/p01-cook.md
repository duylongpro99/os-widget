# Phase 1 cook: app báo lỗi server và token

Nhánh `sync-status-reporting`, worktree `/Users/onedayin20902/personal/os-widget-wt/sync-status-reporting`, gốc `069fd95`. Mã ở commit `56d5f9b`. Chưa merge, chưa push.

## Đã làm

- `SyncStatus` (mới, `OSWidgetKit/Sync/SyncStatus.swift`): năm trạng thái theo yêu cầu, hàm thuần `SyncStatus.next(current:outcome:networkUp:now:)`, ngưỡng `unreachableThreshold = 120` giây, `logName`, `isWarning`, `needsSettings` và `message(now:calendar:)` cho câu chữ tiếng Việt.
- `SyncEngine`: sau mỗi vòng gọi `record(_:)`, phát trạng thái qua `statuses` (`AsyncStream`, giữ bản mới nhất) và ghi `sync.status state=<...>` chỉ khi tên trạng thái đổi. Thuộc tính `status` để đọc trạng thái hiện tại. Tham số mới `networkUp` (mặc định `true`).
- `SystemTriggers`: lớp `NetworkState` (Mutex) được path monitor sẵn có cập nhật; không thêm `NWPathMonitor` thứ hai.
- App: `SyncStatusModel` (`@Observable`) trong `SyncWiring` nhận luồng trạng thái; icon chuyển sang `exclamationmark.triangle` khi `serverUnreachable` hoặc `authFailed` (bản `.fill` khi còn mục chưa đọc, thay cho `tray.full`); dòng trạng thái ở đầu menu chuột phải và một dải dưới tiêu đề danh sách; `authFailed` có nút "Mở Cài đặt…" ở cả hai nơi. `ok` không hiện gì. Không mở popup.

Câu chữ: "Ngoại tuyến · đồng bộ lần cuối HH:mm", "Máy chủ không phản hồi · đồng bộ lần cuối HH:mm" (thêm "ngày dd/MM" khi không phải hôm nay, "chưa đồng bộ lần nào" khi chưa có), "Token sai (lỗi 401)", "Chưa cấu hình máy chủ".

## Quy tắc trạng thái

Thành công là `ok`. 401 hoặc 403 là `authFailed` ngay. Thiếu URL hoặc token là `notConfigured`. Lỗi khác khi không có mạng là `offline` và đặt lại đồng hồ lỗi. Lỗi khác khi có mạng (mạng, 5xx, 408, 429, giải mã, 4xx khác) bắt đầu hoặc nối tiếp một đoạn lỗi; từ 120 giây là `serverUnreachable(since:lastSuccess:)`, trước đó giữ trạng thái cũ. Giờ thành công gần nhất được nhớ qua mọi trạng thái trong `SyncStatus.Tracking`. Phase 7 có thể đặt `serverUnreachable` khi circuit mở mà không sửa `next`.

## Kiểm tra

- `swift test`: 194 trước, 205 sau (9 test `SyncStatusTests`, một test có hai đối số; 2 test mới trong `SyncEngineTests`). Test engine 401 thất bại khi dựng sai rồi pass sau khi sửa phần chuẩn bị test.
- `cargo test --workspace`: 197 pass.
- `xcodegen generate` và `xcodebuild ... CODE_SIGNING_ALLOWED=NO` Debug: BUILD SUCCEEDED; không còn tiến trình build.
- `git grep -n "sync.status" apps/macos`: chỉ một dòng log trong `SyncEngine.swift`, chỉ nội suy tên trạng thái.
- Không có test chập chờn.

## Lệch so với phase

- Sửa thêm `OSWidgetKit/Sync/Triggers.swift` (không có trong danh sách file) vì đây là nơi duy nhất có `NWPathMonitor`; bước của phase yêu cầu lấy trạng thái mạng từ `SystemTriggers`.
- `next` nhận và trả `SyncStatus.Tracking` thay vì `SyncStatus`: chỉ `SyncStatus` không đủ để nhớ lúc bắt đầu đoạn lỗi và giờ thành công gần nhất khi đang `authFailed`.
- Test `withoutCredentialsNothingIsSentAndTheGapIsLoggedOnce` nay chờ thêm dòng `sync.status state=not_configured`, theo yêu cầu 4.
- `SettingsWindow.swift` không cần sửa.

## Còn lại

Kiểm trên app thật ở Phase 6.
