# Review: lõi mô hình và lịch nhắc nhở

Ngày 2026-12-02. Nhánh `feat/reminder-schedule-core` (e7677b5, 9e939bc) so với main 2bb53cc, theo
phase 1 của kế hoạch Local reminders. Kết luận: **đạt, đã merge** sau một bản sửa lỗi.

## Kết quả

- Sửa 1 lỗi: `80c483f fix(reminders): count idle before a lock or sleep toward the break`.
- Thêm test phủ: `9f5e733 test(reminders): cover a removed reminder and a clock set backwards`.
- Merge `6eddbdd` (`--no-ff`). Đánh dấu xong: `cd3cd4c`.
- `swift test` trên main: 438 test trong 42 suite qua (434 dự kiến + 4 test mới của review).
- `xcodegen generate` + `xcodebuild` Debug: BUILD SUCCEEDED; đã xoá derived data.
- Không có test chập chờn.

## Lỗi đã sửa

**Idle trước khi khoá màn hình hoặc ngủ không được tính vào thời gian nghỉ.** `pause(at:)` đặt mốc nghỉ
tại lúc khoá/ngủ, nên trường hợp hay gặp nhất (không có input, rồi màn hình tự tắt sau vài phút) không
bao giờ đủ ngưỡng: với ngưỡng 5 phút, 2 phút idle rồi 4 phút màn hình tắt vẫn giữ nguyên số đếm, trái với
AC2 và Decisions ("không input, khoá màn hình hoặc Mac ngủ"). Sửa: `pause(at:idleSeconds:)` (mặc định 0)
đặt mốc nghỉ ở lần input cuối, `resume` so khoảng đó với ngưỡng
(`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift:92`). Test
`idleBeforeALockCountsTowardTheBreak` hỏng trước khi sửa (đã chạy với tham số có nhưng chưa dùng), qua sau
khi sửa; `idleBeforeAShortLockStillCountsAsUse` giữ hành vi cũ khi tổng thời gian dưới ngưỡng.

## Từng điểm kiểm tra

- `ActiveUseClock` (`.../Reminders/ActiveUseClock.swift`):
  - Idle hoặc pause ≥ ngưỡng reset mọi nhắc nhở: đúng (`:75`, `:105`); idle ngắn hơn vẫn tính là dùng
    máy (`:78-84`). Tick 30 s với idle vượt ngưỡng giữa hai tick: tick có idle ≥ ngưỡng reset, tick đầu
    sau đó chỉ đếm từ lần input cuối (`:81`).
  - Thời gian trong lúc pause không được tính, tick trong lúc pause bị bỏ qua (`:74`).
  - Đồng hồ lùi: `count` bỏ qua delta âm (`:131-132`), tick kế tiếp đếm tiếp từ giờ mới; nay có test
    `clockSetBackwardsCountsNoNegativeTime`.
  - Thêm, sửa, bật lại thì về 0; xoá thì `due` không bao giờ trả id cũ vì chỉ duyệt `order` do
    `setReminders` dựng lại (`:49-63`, `:120`); nay có test `removedReminderIsNeverDue`. Lưu ý: so sánh
    cả `Reminder`, nên sửa tiêu đề hay nội dung cũng reset số đếm (khớp "edited starts at zero").
  - Ngưỡng đổi áp dụng cho lần idle kế tiếp: đúng (`breakThreshold` đọc ở mỗi tick/resume).
- CoreGraphics chỉ xuất hiện ở `systemIdleSeconds()` (`:143`, import `:1`); không có AppKit hay Timer
  trong `Reminders/`. Package vẫn test được.
- `DailySchedule` (`.../Reminders/DailySchedule.swift`): `nextFire` lấy min của `Calendar.nextDate` theo
  từng ngày trong tuần với `.nextTime` và `.first` (`:9-22`); test phủ khoảng trống giữa các ngày, Saigon,
  Berlin mùa xuân (02:30 → 03:00) và mùa thu (bắn một lần ở lần đầu). `missedFire` đúng biên: `(lastCheck,
  now]` (`:33`, `:38`), grace bao gồm biên (`fire >= earliest`), grace 0 không bao giờ trả về (`:33`).
- `ReminderStore` (`.../Reminders/ReminderStore.swift`): file `{"version","settings","reminders"}`; thiếu
  `settings` → mặc định (`:151`); `LossyArray` bỏ một mục hỏng, kể cả `type` lạ, không crash (`:152`);
  ghi `.atomic` (`:123`) chỉ vào thư mục của `StoreLocation` (`:32`); `nil` → chỉ trong bộ nhớ (`:100`,
  `:120`).
  - Mục bị bỏ sẽ mất khỏi file ở lần lưu kế tiếp. **Chấp nhận được**: app là người ghi duy nhất trên một
    Mac, nên mục lạ chỉ xuất hiện khi hạ cấp app sau khi bản mới đã ghi kiểu lịch mới, hoặc khi file bị sửa
    tay; `ItemStore` cũng xử lý `store.json` như vậy. Giữ lại JSON thô của mục lạ sẽ thêm độ phức tạp mà
    không có nhu cầu hiện tại. File hỏng hoàn toàn thì bắt đầu rỗng và bị ghi đè ở lần lưu kế tiếp (`:115`),
    cũng giống `ItemStore`.

## Mutation

Bốn mutation, mỗi cái làm hỏng ít nhất một test, rồi khôi phục:

1. `setReminders` giữ số đếm khi nhắc nhở đổi (`existing.reminder == reminder` → `existing.interval > 0`):
   hỏng `editedOrNewlyEnabledReminderStartsAtZero`.
2. Bỏ "đếm từ lần input cuối" sau nghỉ (`countedUntil = since`): hỏng `idleAsLongAsTheBreakResets`.
3. `repeatedTimePolicy: .first` → `.last`: hỏng `berlinTimeRepeatedByFallBackFiresOnce`.
4. Bỏ `LossyArray` (`[Reminder].self`): hỏng `oneCorruptEntryIsDroppedNotTheFile`.

## Điều phase 3 cần biết

- Gọi `clock.pause(at: now, idleSeconds: ActiveUseClock.systemIdleSeconds())` khi khoá màn hình, tắt màn
  hình hoặc ngủ; không truyền `idleSeconds` thì idle trước đó không tính vào thời gian nghỉ.
- Mỗi tick: `clock.tick(at: now, idleSeconds: ActiveUseClock.systemIdleSeconds())` rồi
  `clock.due(at: now)` với cùng `now`. Khi store đổi: `clock.setReminders(store.reminders)` và
  `clock.apply(store.settings)`.
- Đồng hồ tin vào khoảng thời gian giữa hai tick. Nếu timer bị trễ lâu (App Nap) hoặc giờ hệ thống nhảy
  tới, khoảng đó được tính là dùng máy khi idle lúc tick dưới ngưỡng. Phase 3 nên giữ timer đều (tolerance
  nhỏ, tránh App Nap cho timer này) và xử lý `NSSystemClockDidChange` cho đường đồng hồ dùng máy, không chỉ
  cho lịch theo giờ.
- Lịch theo giờ: runner tự giữ `lastCheck`; `missedFire` chỉ dùng khi thức dậy, khi chạy thường dùng
  `nextFire`.
- API đủ cho form Settings: `Reminder.validated(...)` trả `ReminderValidationError.message` tiếng Việt;
  `ReminderSettings.breakMinutesRange` và `catchUpMinutesRange` cho stepper; `ReminderStore.add` (id đã có
  thì thay) và `update` (id lạ thì bỏ qua). Không thiếu gì cho phase 3 như đang viết.

## Câu hỏi chưa giải quyết

Không có.
