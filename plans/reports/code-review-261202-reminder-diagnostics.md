# Review: log chẩn đoán nhắc nhở và sửa `tick_late` sai

Ngày 2026-12-02. Nhánh `fix/reminder-diagnostics` (5 commit của cook từ 38b6b97, cộng 1 commit test của review). Đã merge vào main bằng `--no-ff` ở c44455a.

## Kết luận

Đạt. Không đổi hành vi bắn, tạm dừng hay đếm. Bản sửa `tick_late` đúng. Mọi dòng log chỉ có id và số. Review tìm được một lỗ hổng test nhỏ: một đột biến trong `maxElapsed` sống sót. Đã thêm test ở 79f577e. Không có phát hiện nào cần operator quyết định.

## Từng mục kiểm

1. **Không đổi hành vi: đạt.** Trong `pause` (`apps/macos/App/Reminders/ReminderRunner.swift:103-109`), idle chỉ được đọc trước vào một biến và truyền đúng giá trị đó cho scheduler. `resume` (`ReminderRunner.swift:112-121`) vẫn gọi `scheduler.resume` rồi `checkDaily` như cũ, dòng log nằm giữa hai lệnh và chỉ đọc. Trong `remindersChanged` (`ReminderRunner.swift:163-168`), phần diff được tính trước `scheduler.update` và lấy `scheduler.settings` làm giá trị cũ, nên không đụng tới trạng thái. Các thành viên mới đều chỉ đọc: `isPaused`, `pauseReasonNames` và `PauseReason.name` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift:35-59`), `trackedCount` và `maxElapsed` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift:65-69`).
2. **Sửa `tick_late`: đạt.** `pausedSinceLastTick = scheduler.isPaused` (`ReminderRunner.swift:92`) được gán sau bước kiểm tra. Tick giữa willSleep và lúc ngủ, tick trong DarkWake trước didWake và các tick còn khoá đều giữ cờ ở `true`. Tick đầu tiên sau lần mở khoá thấy cờ `true` nên không báo, rồi xoá cờ. Một tick trễ thật khi không có tạm dừng nào vẫn thấy cờ `false` và vẫn được báo. Phần này nằm ở target app nên không có unit test. Test `pauseStateStaysUntilEveryReasonEnds` chốt `isPaused`, là giá trị mà phần sửa dựa vào.
3. **Dòng log: đạt.** Các dòng được dựng trong `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderDiagnostics.swift` và chỉ chứa uuid, bool, tên lý do cố định và số nguyên. `privacy: .public` có chủ ý, như doc comment ở dòng 3-4 ghi rõ.
   - `changes` (`ReminderDiagnostics.swift:15-32`) chỉ ra `changed` cho nhắc mới thêm hoặc khác giá trị (sửa, bật, tắt), `removed` cho nhắc bị xoá, và `settings` chỉ khi ngưỡng đổi. Một lần quan sát mà danh sách không đổi thì không ra dòng nào.
   - `pause` và `resume` ghi danh sách lý do sau lời gọi.
   - Heartbeat là `.info` ở mỗi tick thứ 10 và `.debug` ở các tick khác (`ReminderRunner.swift:94-100`).
   - Một notification lặp lại (ví dụ `screensDidWake` sau khi didWake đã gỡ `displayAsleep`) vẫn ra một dòng `resume`. Đó là một dòng cho mỗi sự kiện hệ thống, đúng ý, và có ích khi chẩn đoán.
4. **Chi phí: đạt.** Mỗi tick 30 giây dựng một chuỗi gồm: sort tối đa 3 tên, `map` và `max` trên số nhắc interval (thường 1-3), và vài phép nội suy. Việc này tốn cỡ micro giây cho mỗi 30 giây. Chuỗi được dựng cả khi `.debug` không được lưu, nhưng chi phí đó không đo được với một app trên thanh menu.
5. **Test là thật: đạt sau khi bổ sung.** Kết quả chạy đột biến bằng `swift test --filter`, mỗi lần đều đã khôi phục:

| Đột biến | Kết quả |
|---|---|
| `isPaused` luôn trả `false` | 3 test hỏng (`pauseStateStaysUntilEveryReasonEnds`, `lockSleepDarkWakeUnlockSequenceResumesCounting`, `heartbeatReportsPauseStateAndCounts`) |
| `changes` báo mọi nhắc, bỏ điều kiện so sánh | 2 test hỏng (`unchangedRemindersGiveNoChange`, `addedEditedAndToggledRemindersAreReportedOnce`) |
| `settings` ra dòng ở mọi lần gọi | 3 test hỏng |
| `maxElapsed` dùng `min` thay `max` | **sống sót**, vì test chỉ có một nhắc. Đã sửa ở 79f577e |

## Sửa trên nhánh

- 79f577e `test(reminders)`: thêm `heartbeatReportsTheLargestCountAmongSeveralReminders`. Test có hai nhắc interval, một nhắc đang đếm 30 giây và một nhắc mới thêm bằng 0, và kỳ vọng `tracked=2 max_elapsed_s=30`. Với đột biến `min`, test này hỏng. Với code đúng, test qua.

## Kiểm trên main sau khi merge

- `swift test`: 479 test trong 44 suite, đều qua (cook báo 478, cộng 1 test của review). Không có test chập chờn.
- Release `xcodebuild` (xcodegen rồi build vào derived data nháp): BUILD SUCCEEDED. Đã gỡ đăng ký LaunchServices của bản build và xoá derived data. `pluginkit` còn đúng một plug-in, của /Applications.

## Cần kiểm trên bản cài

1. Bật rồi tắt một nhắc trong Cài đặt: log có `reminder.changed … enabled=true` rồi `enabled=false`.
2. Khoá, để màn hình tắt và máy ngủ, rồi mở khoá: có đủ `reminder.pause` và `reminder.resume` cho từng lý do, lần resume cuối có `counting=true`, và không có `reminder.tick_late` sau lần ngủ.
3. Với `log stream --level debug`, heartbeat xuất hiện mỗi 30 giây. Không bật debug thì heartbeat xuất hiện mỗi 5 phút.

## Câu hỏi còn mở

Không có.
