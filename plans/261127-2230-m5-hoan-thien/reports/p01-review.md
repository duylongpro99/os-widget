# Báo cáo review: app báo lỗi server và token

Nhánh `sync-status-reporting` (đầu nhánh lúc review `c28e6cf`, gốc `069fd95`). Kết quả: đạt sau hai sửa nhỏ trên nhánh (`72eaf0a`, `b301030`). `swift test` trên nhánh: 206 pass (205 của cook cộng một test mới).

## Đối chiếu yêu cầu
1. `SyncStatus` (`Sendable`, `Equatable`) có đủ năm trạng thái; hàm thuần `SyncStatus.next(current:outcome:networkUp:now:)`: đạt (nhận và trả `Tracking`, xem bên dưới).
2. `serverUnreachable` chỉ khi lỗi kéo dài từ 120 giây và máy có mạng; dưới ngưỡng giữ trạng thái cũ; không có mạng là `offline`: đạt.
3. 401 và 403 là `authFailed` ngay ở vòng đó; vòng thành công sau đó về `ok`: đạt (`refusedTokenIsAuthFailedAtOnce`, `authFailedThenSuccessIsOk`). Đổi token ghi `UserDefaults`, `settingsMayHaveChanged` chạy một vòng nên trạng thái được xoá ngay sau khi sửa token.
4. Trạng thái phát qua `AsyncStream` sau mỗi vòng; `sync.status state=<...>` chỉ ghi khi tên trạng thái đổi, chỉ nội suy tên trạng thái, không token hay URL: đạt.
5. Icon chuyển sang tam giác cảnh báo khi `serverUnreachable` hoặc `authFailed` (bản `.fill` khi còn mục chưa đọc); dòng đầu menu chuột phải và dải dưới tiêu đề danh sách ghi trạng thái kèm giờ đồng bộ lần cuối; `authFailed` có "Mở Cài đặt…"; `ok` không hiện gì; không đường nào mở popup: đạt.
6. Chuỗi tiếng Việt: đạt.

D43 "A": lỗi server từ 2 phút khi có mạng thì cảnh báo kèm giờ thành công gần nhất; 401/403 "Token sai" ngay kèm nút Cài đặt; không mạng "Ngoại tuyến"; không popup. Đạt. Circuit breaker và giới hạn tần suất thuộc Phase 7, không review ở đây.

## Các lệch đã được supervisor chấp nhận, đã kiểm
- `Triggers.swift`: chỉ thêm `NetworkState` (Mutex, mặc định "có mạng") và một dòng `network.set(up:)` trong `pathUpdateHandler` có sẵn. Logic "mạng có lại thì sync" không đổi; tham số `network` có giá trị mặc định nên lời gọi khác không đổi. `start()` có `guard observers.isEmpty`, và `SyncWiring` chỉ tạo một `SystemTriggers`, nên chỉ có một `NWPathMonitor`.
- `next()` nhận và trả `SyncStatus.Tracking`: vẫn thuần (chỉ phụ thuộc đối số). `Tracking.status` là `public var`, nên Phase 7 đặt được `serverUnreachable` khi circuit mở ngay trong `SyncEngine` mà không sửa `next()`; một vòng thử hỏng khi `halfOpen` dưới ngưỡng giữ trạng thái cũ, nên không ghi đè trạng thái Phase 7 đặt.
- Test `not_configured` cũ chờ thêm dòng `sync.status state=not_configured`: đúng yêu cầu 4.
- `SettingsWindow.swift` không sửa: nút trong menu dùng `showSettings` có sẵn; nút trong danh sách đóng popover rồi gọi `settingsWindow.show()` của `SettingsWindowController` có sẵn. Cùng một cửa sổ Cài đặt.

## Kiểm bằng đọc mã
- Luồng trạng thái kết thúc cùng engine: `deinit` của `SyncEngine` gọi `finish()`. Lỗi tìm thấy: task trạng thái trong `SyncRuntime` giữ `engine` nên engine không bao giờ được giải phóng và vòng lặp không bao giờ kết thúc. Thực tế `SyncRuntime` sống suốt đời app nên không rò gì thêm, nhưng không đúng hợp đồng. Đã sửa (xem dưới).
- Cập nhật UI trên main actor: `SyncRuntime` và `SyncStatusModel` là `@MainActor`, task tạo trong `start()` kế thừa main actor nên `status.update` chạy trên main actor (trình biên dịch bắt buộc). `MenuBarController` quan sát `syncStatus.status` cùng `withObservationTracking` có sẵn, closure dùng `[weak self]`; `StatusMenu` dựng lại mỗi lần mở nên đọc trạng thái mới nhất.
- Đi offline không bao giờ cho cảnh báo server: nhánh `!networkUp` trả `offline` trước nhánh lỗi server, và `offline` không đổi icon.
- Đoạn lỗi bắt đầu trước khi mất mạng không tính thời gian offline: nhánh `offline` đặt `failingSince = nil`, có mạng lại thì đoạn lỗi bắt đầu lại (`noNetworkIsOfflineAtOnceAndRestartsTheFailingStretch`).

## Sửa trên nhánh
- `72eaf0a` fix(macos): task trạng thái giữ luồng thay vì engine; test mới `theStatusStreamEndsWhenTheEngineGoesAway` (giới hạn 1 phút) kiểm luồng kết thúc khi engine bị giải phóng.
- `b301030` test(macos): thêm giới hạn 1 phút cho `refusedTokenPublishesAuthFailedAndLogsTheStateOnceOverTwoRounds`. Khi bỏ nhánh 401/403, vòng đầu không phát trạng thái nào và test chờ luồng mãi thay vì hỏng (thấy được ở kiểm đột biến).

## Kiểm đột biến
Sửa tạm `SyncStatus.swift` rồi khôi phục bằng `git checkout` (cây làm việc sạch sau mỗi lần).
- Ngưỡng 120 thành 0: 4 test `SyncStatusTests` hỏng (`networkErrorsForAMinuteThenSuccessNeverReportTheServer`, `serverErrorsForMoreThanTwoMinutesWithNetworkReportTheServer`, `aServerDownSinceLaunchIsReportedWithoutALastSuccess`, `noNetworkIsOfflineAtOnceAndRestartsTheFailingStretch`).
- Bỏ nhánh 401/403: `refusedTokenIsAuthFailedAtOnce` (cả 401 và 403) và `authFailedThenSuccessIsOk` hỏng; test engine 401 treo, nay có giới hạn thời gian.
- Nhánh offline không đặt lại đoạn lỗi: `noNetworkIsOfflineAtOnceAndRestartsTheFailingStretch` hỏng.

## Ghi chú không chặn (để Phase 7 hoặc Phase 6 xem)
- Đoạn lỗi chỉ được đặt lại khi thành công, mất mạng, 401/403 hay thiếu cấu hình, không đặt lại khi máy ngủ. Nếu vòng cuối trước khi ngủ hỏng trong lúc path vẫn "satisfied" và vòng đầu sau khi thức cũng hỏng (DNS chưa sẵn), cảnh báo hiện ngay thay vì chờ 120 giây, rồi tắt ở vòng thử lại thành công vài giây sau. Phase 7 đổi nhịp thử lại nên là nơi hợp lý để quyết (ví dụ đặt lại đoạn lỗi khi thức). Kiểm trên app thật ở Phase 6.
- Lỗi không tạm thời khi có mạng (404, giải mã) cũng tính vào đoạn lỗi; chúng không hẹn thử lại nên vòng kế là poll 5 phút, và cảnh báo hiện ở vòng đó. Phù hợp với ý "server không phản hồi đúng"; ghi lại để Phase 7 thống nhất với circuit breaker (chỉ đếm lỗi tạm thời).

## Câu hỏi chưa giải quyết
Không có.
