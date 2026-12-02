# Báo cáo: thêm log chẩn đoán cho bộ chạy nhắc nhở và sửa `tick_late` sai

Ngày 2026-12-02. Nhánh `fix/reminder-diagnostics`, worktree `/Users/onedayin20902/personal/os-widget-reminder-diagnostics`, tách từ main 38b6b97. Không đổi hành vi bắn, tạm dừng hay đếm.

## Kết quả

- `tick_late` sai đã sửa: tick chạy giữa willSleep và lúc ngủ không còn xoá cờ `pausedSinceLastTick`.
- Thêm các dòng log `reminder.changed`, `reminder.removed`, `reminder.settings`, `reminder.pause`, `reminder.resume`, `reminder.heartbeat`. Chỉ có id và số, không có tiêu đề hay nội dung, đều `privacy: .public`.
- Thêm test hồi quy cho chuỗi khoá, tắt màn hình, willSleep, tick trước khi ngủ, tick trong DarkWake, didWake, màn hình thức, mở khoá, rồi dùng máy.
- `swift test`: 478 test trong 44 suite, đều qua (trước là 469 trong 43). Không sửa test cũ nào.
- `xcodebuild` Debug: BUILD SUCCEEDED. Đã xoá derived data và gỡ đăng ký LaunchServices/pluginkit của bản build này (còn lại đúng một plug-in, của /Applications).

## Commit

| SHA | Nội dung |
|---|---|
| ee46eb9 | sửa `tick_late` + test `pauseStateStaysUntilEveryReasonEnds` (hỏng trước khi sửa: lỗi biên dịch "no member isPaused") |
| 7595f39 | `ReminderDiagnostics`, `trackedCount`, `maxElapsed`, `pauseReasonNames` + 7 test |
| d615278 | test hồi quy `lockSleepDarkWakeUnlockSequenceResumesCounting` (qua cả trước lẫn sau, là bản chốt hành vi) |
| 5dbb4ae | nối các dòng log vào `ReminderRunner` |

## Chi tiết

- `ReminderScheduler.isPaused`: `OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift:56`. Runner: `pausedSinceLastTick = scheduler.isPaused` ở `apps/macos/App/Reminders/ReminderRunner.swift:92`.
- Dòng log phát từ `ReminderRunner.swift`: heartbeat 95-99 (`.info` mỗi tick thứ 10, `.debug` các tick khác), pause 108, resume 119, changed/removed/settings 167 (trong `remindersChanged`, chỉ cho phần thật sự đổi).
- Ví dụ:
  - `reminder.changed id=<uuid> enabled=false kind=interval`
  - `reminder.removed id=<uuid>`
  - `reminder.settings break_min=10 catchup_min=0`
  - `reminder.pause reason=screenLocked reasons=displayAsleep,screenLocked idle_s=12`
  - `reminder.resume reason=screenLocked reasons=none counting=true`
  - `reminder.heartbeat paused=false reasons=none tracked=1 max_elapsed_s=30`
- Một nhắc được sửa tiêu đề hoặc nội dung cũng ra dòng `changed` (chỉ id, enabled, kind).
- `idle_s` không có trong heartbeat, đúng theo brief.
- Phần tự chữa theo trạng thái khoá không nằm trong việc này.

## Cần kiểm trên bản cài

1. Bật rồi tắt một nhắc trong Cài đặt: log phải có `reminder.changed … enabled=true/false`.
2. Khoá, để màn hình tắt và máy ngủ, mở khoá: có đủ `reminder.pause`/`reminder.resume`, lần resume cuối `counting=true`, và không còn `tick_late` sau lần ngủ.
3. `log stream --level debug` thấy heartbeat mỗi 30 giây; không bật debug thì chỉ thấy mỗi 5 phút.

## Câu hỏi còn mở

Không có.
