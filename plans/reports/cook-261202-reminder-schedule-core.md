# Báo cáo: lõi mô hình và lịch nhắc nhở

Ngày 2026-12-02. Nhánh `feat/reminder-schedule-core`, worktree
`/Users/onedayin20902/personal/os-widget-reminder-schedule-core`, tách từ main `67f7e31`.
Code ở commit `e7677b5`.

## Kết quả

Các type thuần (không AppKit, không timer) đã có trong `OSWidgetKit/Reminders/`, kèm 41 test mới.
`swift test --filter ReminderCoreTests` qua 41 test trong 5 suite; `swift test` qua 418 test trong
41 suite (trước đó 377 trong 36). Không có cảnh báo biên dịch trong các file mới.

## Spike: thời gian idle trong App Sandbox

**Kết luận: dùng được.** `CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType:)`
với kiểu "any input" chạy trong App Sandbox mà không hiện hộp thoại xin quyền.

- Cách làm: một app tối thiểu `IdleSpike.app` (Info.plist với bundle id `local.spike.idle`, ký ad-hoc
  với entitlement `com.apple.security.app-sandbox`) trong thư mục scratchpad, chạy trực tiếp file thực
  thi (không qua `open`, nên không đăng ký LaunchServices). Đã xác nhận sandbox có hiệu lực:
  `NSHomeDirectory()` trỏ vào `~/Library/Containers/local.spike.idle/Data` và không đọc được `~/.zshrc`.
  Lấy mẫu mỗi giây trong 60 giây, so ba nguồn: `.combinedSessionState`, `.hidSystemState` và
  `HIDIdleTime` của IOKit.
- Giá trị quan sát: trong 60 giây, `.combinedSessionState` nằm trong khoảng 0,62–29,62 s. Có một quãng
  không có input giá trị tăng đều 1,50 → 29,62 s rồi về 0,62 s khi có input; các quãng khác dao động
  0,6–3,1 s khi đang dùng máy. `.hidSystemState` trùng khớp từng mẫu; `HIDIdleTime` của IOKit lệch dưới
  1 s.
- **Cạm bẫy phải tránh:** kế hoạch ghi `eventType: .null` là giá trị `kCGAnyInputEventType`. Sai:
  `.null` là 0, còn any-input là `~0` (`UInt32.max`). Với `.null` hàm trả về số rất lớn và tăng đều
  (khoảng 419 857 s), không theo input. Vì vậy `ActiveUseClock.systemIdleSeconds()` gói sẵn lời gọi
  đúng, và có test khoá giá trị `~0`.
- Ghi nhận phụ: ở lần chạy đầu, `.combinedSessionState` đứng quanh 0,5–1 s suốt vài chục giây trong khi
  `HIDIdleTime` lấy sau đó tăng bình thường. Hai phép đo không cùng lúc nên không kết luận được;
  nếu có công cụ tự động gửi event tổng hợp thì nó được tính là input. Không ảnh hưởng thiết kế.
- Dọn dẹp: đã xoá bundle, binary và dữ liệu spike. Còn lại
  `~/Library/Containers/local.spike.idle/.com.apple.containermanagerd.metadata.plist` (32 KB) vì macOS
  không cho Terminal xoá metadata container; có thể xoá bằng Finder. Không có đăng ký LaunchServices.

## API công khai (cho phase 3)

- `struct Reminder: Codable, Identifiable, Hashable, Sendable`: `id: UUID`, `title`, `text`,
  `enabled`, `schedule`; `init(id:title:text:enabled:schedule:)` (không kiểm tra);
  `static func validated(id:title:text:enabled:schedule:) -> Result<Reminder, ReminderValidationError>`
  (cắt khoảng trắng tiêu đề); `func validated() -> Result<...>`; `var validationError: ReminderValidationError?`.
- `enum Schedule: Codable, Hashable, Sendable`: `.activeUse(minutes:)`, `.daily(hour:minute:weekdays:)`;
  hằng `activeUseMinutes` (1...480), `hours`, `minutes`, `weekdayRange` (1...7, 1 là Chủ nhật);
  `var validationError`.
- `enum ReminderValidationError: Error, Equatable, Sendable`: `emptyTitle`, `multilineTitle`,
  `intervalOutOfRange`, `timeOutOfRange`, `noWeekdays`, `weekdayOutOfRange`; `var message: String`
  (tiếng Việt, cho form Settings).
- `struct ReminderSettings: Codable, Hashable, Sendable`: `breakMinutes` (1...60), `catchUpMinutes`
  (0...240); `static let default` (5, 60), `breakMinutesRange`, `catchUpMinutesRange`;
  `init(breakMinutes:catchUpMinutes:)` kẹp giá trị vào khoảng; `breakSeconds`, `catchUpSeconds`.
- `@MainActor @Observable final class ReminderStore`: `static let fileName`; `reminders`, `settings`
  (chỉ đọc); `init(location: StoreLocation?)`, `static func live()`, `reminder(id:)`,
  `add(_:) throws(ReminderValidationError)` (id đã có thì thay thế), `update(_:) throws(ReminderValidationError)`
  (id lạ thì bỏ qua), `remove(id:)`, `setEnabled(id:_:)`, `setSettings(_:)`.
- `struct ActiveUseClock: Sendable, Equatable`: `var breakThreshold`, `isPaused`;
  `init(breakThreshold:)`, `init(settings:)`, `apply(_ settings:)`, `setReminders(_:)`,
  `elapsed(for:) -> TimeInterval?`, `tick(at:idleSeconds:)`, `pause(at:)`, `resume(at:)`,
  `due(at:) -> [Reminder.ID]`, `static func systemIdleSeconds() -> TimeInterval`.
- `enum DailySchedule`: `nextFire(after:schedule:calendar:) -> Date?`,
  `missedFire(lastCheck:now:schedule:graceSeconds:calendar:) -> Date?` (`calendar` mặc định `.current`).

Cách gọi dự kiến từ timer 30 giây: `clock.tick(at: now, idleSeconds: ActiveUseClock.systemIdleSeconds())`
rồi `clock.due(at: now)`; gọi `clock.setReminders(store.reminders)` và `clock.apply(store.settings)` khi
store đổi; `pause`/`resume` theo khoá màn hình và sleep/wake.

## Định dạng `reminders.json`

```json
{"reminders":[{"enabled":true,"id":"6E2C1B0A-…","schedule":{"minutes":20,"type":"active_use"},"text":"","title":"Nhìn xa 6 m"},
              {"enabled":true,"id":"…","schedule":{"hour":9,"minute":30,"type":"daily","weekdays":[2,6]},"text":"","title":"…"}],
 "settings":{"break_minutes":5,"catch_up_minutes":60},
 "version":1}
```

Khoá sắp xếp theo thứ tự chữ cái (dùng encoder của `ServerJSON`), `weekdays` được sắp xếp. Thiếu
`settings` thì lấy mặc định; thiếu một khoá trong `settings` thì khoá đó lấy mặc định. Một mục hỏng
(id sai, tiêu đề rỗng, phút ngoài khoảng, `type` lạ) bị bỏ, các mục khác giữ nguyên.

## Test

- Kiểm tra hợp lệ (8): tiêu đề rỗng, nhiều dòng, cắt khoảng trắng; phút ngoài và tại biên; giờ, phút,
  ngày trong tuần; mọi lỗi có thông báo; settings bị kẹp.
- Đồng hồ dùng máy (11): bắn đúng tại 20 phút tick; `due` đếm tới thời điểm của nó; idle 4 phút vẫn
  tính; idle đúng 5 phút reset và lần bắn kế tiếp đến 20 phút sau khi quay lại; pause ≥ 5 phút reset;
  pause ngắn giữ số đếm nhưng không tính thời gian pause; hai nhắc nhở khác khoảng đếm riêng; sửa hoặc
  bật lại thì về 0; nhắc theo giờ không bị theo dõi; đổi ngưỡng áp dụng cho lần idle kế tiếp; giá trị
  any-input là `~0`.
- Lịch theo giờ (14): bỏ qua ngày không chọn; luôn sau thời điểm cho trước; nhắc theo khoảng không có
  lần bắn; Asia/Saigon giữ giờ địa phương; Europe/Berlin khi chuyển giờ mùa xuân (02:30 không tồn tại →
  03:00) và mùa thu (02:30 lặp → bắn một lần ở lần đầu) và giữ giờ đồng hồ treo tường; bắn bị lỡ trong
  grace, đúng biên grace, quá một phút, grace 0, chỉ trả lần gần nhất, không tính lần đúng bằng
  `lastCheck`, không tính ngày không chọn.
- Store (8): khởi động lại giữ nhắc nhở và settings; định dạng file; thiếu settings; một mục hỏng bị bỏ;
  file không đọc được thì rỗng; nhắc nhở sai không được lưu; sửa, xoá, bật/tắt; settings bị kẹp khi lưu.
- Fail-before đã chạy: đổi `idleSeconds >= breakThreshold` thành `>` làm hỏng
  `idleAsLongAsTheBreakResets` và `changedBreakThresholdAppliesToTheNextIdleStretch`; đổi
  `fire >= earliest` thành `>` trong `missedFire` làm hỏng `missedFireExactlyAtTheGraceIsReturned`.
  Khôi phục xong cả 41 test qua lại.

## Khác với phase và lý do

- Spike dùng app sandbox riêng ngoài repo thay vì build Debug của app, đúng phương án brief cho phép;
  kết quả được ghi ở báo cáo này, không ghi vào file phase (brief không cho sửa thư mục plan).
- Thêm `ActiveUseClock.systemIdleSeconds()` (CoreGraphics, không AppKit) để phase 3 không lặp lại lỗi
  `.null` của kế hoạch.
- Sau một lần nghỉ, tick đầu tiên chỉ đếm từ lần input cuối (`now - idleSeconds`) thay vì từ tick trước,
  để "lần bắn kế tiếp đến 20 phút sau khi người dùng quay lại" (AC2) chính xác tới giây thay vì sai tới
  30 giây.
- `Reminder` giải mã có kiểm tra hợp lệ, nên một mục ngoài khoảng trong file cũng bị bỏ như mục hỏng.
- `ReminderValidationError` thay cho chuỗi lỗi thuần, có `message` tiếng Việt cho form.

## Giới hạn còn lại

- File `reminders.json` hỏng hoàn toàn thì store khởi đầu rỗng và lần lưu kế tiếp ghi đè, giống
  `ItemStore` với `store.json`.
- Một bản app cũ gặp `type` lịch mới sẽ bỏ mục đó và xoá nó ở lần lưu kế tiếp.
- `missedFire` chỉ dành cho bắt kịp khi thức dậy; khi chạy bình thường, phase 3 nên dùng `nextFire`
  (với grace 0, `missedFire` không bao giờ trả về gì).
- Đồng hồ tin vào thời gian giữa hai tick: nếu timer của app bị trì hoãn lâu (App Nap) mà không có
  `pause`, khoảng đó được tính là dùng máy khi idle vẫn dưới ngưỡng.

## Câu hỏi chưa giải quyết

Không có.
