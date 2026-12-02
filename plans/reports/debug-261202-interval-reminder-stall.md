# Chẩn đoán: nhắc "mỗi N phút dùng máy" ngừng bắn sau khoá màn hình và ngủ máy

Ngày 2026-12-02, trên bản cài `/Applications/What's up.app` (pid 91959, bản Release của 73358d2), main ở 8fdf967.

## Kết luận

Không có lỗi nào trong đường đếm thời gian dùng máy được chứng minh. Nhắc mỗi 2 phút (id `a27ccb1c…`) im lặng vì nó **đang tắt** trong app. Nó bị tắt vào khoảng giữa 12:04:49 (lần bắn cuối) và 12:21:14. App không hề bị kẹt ở trạng thái tạm dừng. Các phép thử lúc 13:26 (khoá không ngủ) và 13:43–13:47 (ngưỡng nghỉ 60) đều chạy khi nhắc đã tắt, nên không chứng minh được gì về lỗi.

Lỗi thật còn lại có hai việc nhỏ. Thứ nhất, dòng `reminder.tick_late gap_s=311` là báo sai. Thứ hai, log thiếu: một lần bật/tắt nhắc, một lần tạm dừng và một lần chạy lại hiện không để lại dấu vết nào. Chính chỗ thiếu này làm cho việc tắt nhắc bị tưởng là app kẹt.

## Bằng chứng

### 1. Trạng thái sống của tiến trình (lldb attach chỉ đọc, đã detach, app vẫn chạy)

App có `get-task-allow`, nên lldb attach được. Tôi đọc qua `Mirror` của Swift, không in tiêu đề hay nội dung nhắc. Kết quả lúc 13:50:50:

- `ReminderStore.reminders` và `scheduler.reminders` đều có `A27CCB1C… enabled=false schedule=activeUse(minutes: 2)`. Hai nhắc theo giờ (12:17 và 12:20, T4) đang bật.
- `activeUse.isPaused=false`, `scheduler.pauseReasons` rỗng, `activeUse.order=[]` (không theo dõi nhắc interval nào), `lastTickWasActive=true`, `breakThreshold=120`.
- `tickTimer valid=true interval=30`, `fireDate` cách hiện tại 8 giây. `lastDailyCheck` là 13:50:29, nghĩa là tick vẫn chạy đều. `activity=nil` vì không còn nhắc interval nào bật. `observers.count=8`.
- `sample` 3 giây cho thấy luồng chính đứng yên trong run loop (`mach_msg2_trap`), không bị treo.

### 2. Thời điểm nhắc bị tắt

- Theo transcript của phiên p04-verify, lúc 11:38:21 phiên đó bật nhắc bằng accessibility. Nhắc bắn đều 2 phút một lần từ 11:40:20 đến 12:04:49 (`app.log` của phiên đó).
- Lúc 12:21:14, chính phiên đó đọc bằng AX `value of checkbox 1 of UI element 1 of rows …` và nhận được `0, 1, 1`. Vậy dòng 1 (nhắc 2 phút) đã tắt từ trước 12:21:14. Phiên đó bị ngắt ngay sau lần đọc ấy nên không nhận ra điều này.
- Trong code, chỉ có một đường tắt nhắc là `ReminderStore.setEnabled` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderStore.swift:83`). Nơi gọi duy nhất là công tắc của dòng trong Cài đặt (`apps/macos/App/Settings/RemindersSettingsView.swift:40`). App không ghi log nào cho thay đổi này, nên log không cho biết ai đã tắt và lúc nào. Trong khoảng 12:16:06–12:17:09, script `ctl.sh` của p04 đã điều khiển cửa sổ Cài đặt bằng AX (sửa dòng 2 và 3, đặt catch-up về 0). Supervisor đang cho p04 kiểm tra xem script đó có gạt nhầm dòng 1 hay không.

### 3. Phát lại đúng dòng thời gian của log trên `ReminderScheduler` thật

Tôi dựng một package nháp ngoài repo, phụ thuộc OSWidgetKit ở 8fdf967. Nó phát lại các sự kiện với giờ thật: tick 30 giây; khoá 12:05:47.448; tắt màn hình 12:06:17; willSleep 12:10:34.279; tick cuối trước khi ngủ 12:10:49; tick trong DarkWake 12:16:00.765, xảy ra *trước* didWake; didWake 12:16:01.328; màn hình thức 12:16:02.058; mở khoá 12:16:05.691. Ngưỡng nghỉ là 2 phút, idle tăng dần trong lúc khoá và bằng 1 giây sau khi mở khoá.

| Kịch bản | Nhắc interval bắn | Cuối cùng còn tạm dừng |
|---|---|---|
| A. Mọi thông báo đều tới | 12:04:49, **12:18:30**, 12:20:30, 12:22:30, … | không |
| B. Mất thông báo mở khoá | chỉ 12:04:49 | **có** |
| C. Nhắc bị tắt lúc 12:16:13 | chỉ 12:04:49 | không |

Scheduler xử lý đúng chuỗi sự kiện thật. Trạng thái sống của app (không tạm dừng, không theo dõi nhắc nào) khớp với C, không khớp với B.

### 4. Harness thông báo phân tán (giả thuyết 1)

Tôi dựng một app nháp với `setActivationPolicy(.accessory)`, không bao giờ active, không sandbox. Nó quan sát hai tên riêng `local.dnh.locked` và `local.dnh.unlocked` theo hai cách: `addObserver(forName:object:queue:)` giống app, và `suspensionBehavior: .deliverImmediately`. Một tiến trình khác bắn cặp thông báo: liền nhau, cách 1 giây, 5 cặp dồn dập, và cách 15 giây. Kết quả: cả hai cách đều nhận **đủ mọi thông báo, đúng thứ tự, cùng mili giây**. Trong suốt phép thử, `suspended=false` và `active=false`. Vậy NSApplication không tự treo việc giao thông báo khi app không active. Thêm vào đó, trên tiến trình sống, `pauseReasons` rỗng sau lần mở khoá 13:41:08, chứng tỏ thông báo `com.apple.screenIsUnlocked` thật đã tới được app đang chạy sandbox.

## Từng giả thuyết

1. **Không gỡ được `screenLocked` vì thông báo bị giữ hoặc gộp: bị loại.** Harness cho thấy không có giữ hay gộp với app accessory không active. Trên tiến trình sống, `pauseReasons` rỗng và `isPaused=false`. Nếu lần mở khoá 12:16 bị mất thì lần mở khoá 13:28 cũng gỡ được lý do này. Thế nhưng nhắc vẫn không bắn sau 13:28, đúng như kịch bản C dự đoán, còn B thì không giải thích được.
2. **Timer tick chết sau khi thức: bị loại.** Timer `valid=true` với `fireDate` ở tương lai gần, `lastDailyCheck` được cập nhật 21 giây trước lúc đọc, và có `tick_late` lúc 12:16:00 nên tick đã chạy ngay khi thức.
3. **Lý do tạm dừng khác bị kẹt, hoặc `ActiveUseClock` ở trạng thái không đếm: bị loại cho trạng thái hiện tại.** Mọi trường đều ở trạng thái "đang chạy" (`isPaused=false`, `countedUntil` mới, `lastTickWasActive=true`). Việc đổi cài đặt trong lúc tạm dừng không đụng tới `isPaused` (`ActiveUseClock.setReminders` và `apply`). Kịch bản A phát lại đúng chuỗi DarkWake → didWake → screensDidWake → unlock và vẫn bắn.
4. **Idle đọc sai (≥ ngưỡng): bị loại.** Lúc đọc, idle là 0,55 giây. Hơn nữa, với nhắc đã tắt thì idle không còn liên quan.

Các đường có thể làm bộ đếm im lặng trong khi nhắc theo giờ vẫn bắn, theo code:

- Nhắc interval bị tắt, bị xoá hoặc bị đổi sang theo giờ. Đây là đường đã xảy ra.
- Một `PauseReason` không bao giờ được gỡ. Đó là `screenLocked` nếu mất `screenIsUnlocked`, hoặc `displayAsleep` nếu mất `screensDidWake` mà máy cũng không ngủ rồi thức (`ReminderScheduler.swift:94-100`).
- Idle luôn ≥ ngưỡng nghỉ, làm `resetAll` ở mỗi tick (`ActiveUseClock.swift:72-75`).
- Timer tick bị huỷ. Chỉ có `deinit` làm việc này. Một tick đến trễ vẫn đếm được.
- Nhắc vừa được sửa hoặc vừa bật lại thì đếm lại từ 0. Đường này chỉ làm trễ, không làm im lặng mãi.

## Dòng `tick_late gap_s=311`: báo sai, xác nhận

12:16:00.765 − 311 giây ≈ 12:10:49.8. Đó là một tick nằm *giữa* willSleep (12:10:34.279) và lúc ngủ thật (12:11:04). `pause(.systemAsleep)` đặt `pausedSinceLastTick = true`, nhưng tick 12:10:49 lại xoá cờ này (`apps/macos/App/Reminders/ReminderRunner.swift:93`) trong khi scheduler vẫn đang tạm dừng. Vì vậy tick đầu tiên sau khi thức coi khoảng ngủ là "tick trễ". Dòng log này vô hại cho việc đếm, vì clock đang tạm dừng, nhưng nó dễ gây hiểu lầm.

Đề xuất sửa:

- `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift:45`: thêm `public var isPaused: Bool { !pauseReasons.isEmpty }` và `public var pauseReasonNames: [String]` (tên đã sắp xếp, dùng cho log).
- `apps/macos/App/Reminders/ReminderRunner.swift:93`: thay `pausedSinceLastTick = false` bằng `pausedSinceLastTick = scheduler.isPaused`. Cờ sẽ chỉ được xoá ở tick đầu tiên chạy sau khi mọi lý do tạm dừng đã hết.

## Đề xuất sửa và log cần thêm

Không cần sửa logic đếm. Bản sửa nên gồm:

1. **Log cấu hình** trong `remindersChanged()` (`apps/macos/App/Reminders/ReminderRunner.swift:132-149`). Với mỗi nhắc có `enabled` hoặc `schedule` thay đổi, ghi `reminder.changed id=<uuid> enabled=<bool> kind=<interval|daily>`. Với nhắc bị xoá, ghi `reminder.removed id=<uuid>`. Khi đổi ngưỡng, ghi `reminder.settings break_min=<n> catchup_min=<n>`. Chỉ ghi id, không ghi tiêu đề hay nội dung. Mức `.info`, `privacy: .public` cho id và số.
2. **Log tạm dừng và chạy lại** trong `pause(_:)` và `resume(_:)` (`ReminderRunner.swift:96-105`): `reminder.pause reason=<r> reasons=<danh sách sau khi thêm> idle_s=<n>` và `reminder.resume reason=<r> reasons=<danh sách còn lại> counting=<bool>`. Mức `.info`, vì mỗi ngày chỉ có vài lần.
3. **Nhịp tick**: cứ 10 tick (5 phút) ghi một dòng `.info` `reminder.heartbeat paused=<bool> reasons=<…> tracked=<n> max_elapsed_s=<n> idle_s=<n>`. Tick còn lại ghi `.debug` cùng nội dung, mức này không được lưu trừ khi đang `log stream --level debug`. Chi phí: một chuỗi format mỗi 30 giây, không đáng kể. Để có `tracked` và `max_elapsed_s`, cần thêm vào `ActiveUseClock` một thuộc tính `public var trackedCount: Int` và `public var maxElapsed: TimeInterval`.
4. **Sửa `tick_late`** như phần trên.

### Test đề xuất

- `ReminderSchedulerTests` (OSWidgetKit), cấp scheduler: `realLockSleepDarkWakeSequenceResumesCounting`. Test phát lại đúng chuỗi ở kịch bản A, gồm cả tick trong DarkWake trước didWake, và kỳ vọng nhắc interval 2 phút bắn ở tick thứ 5 sau khi mở khoá. **Test này qua ngay hôm nay.** Nó là test hồi quy chốt hành vi đúng, không phải test tái hiện lỗi, vì không có lỗi đếm để tái hiện.
- `pauseStateStaysUntilEveryReasonEnds`: sau `pause(.screenLocked)`, `pause(.systemAsleep)`, rồi `tick`, kỳ vọng `scheduler.isPaused == true`. Sau `resume(.systemAsleep)`, vẫn kỳ vọng `true`. Sau `resume(.screenLocked)`, kỳ vọng `false`. **Hôm nay test này hỏng** vì chưa có `isPaused`, tức là hỏng ở bước biên dịch. Đây là test thất bại duy nhất có thể viết ở cấp scheduler. Phần `tick_late` nằm trong `ReminderRunner` (target app) nên không có unit test.

### Có cần phòng thủ "mất một thông báo là kẹt mãi" không

Harness và tiến trình sống không cho thấy thông báo bị mất, nên đây không phải nguyên nhân. Tuy vậy, kịch bản B cho thấy hậu quả nặng: mất một thông báo mở khoá là ngừng đếm mãi. Khuyến nghị của tôi là thêm một phòng thủ rẻ, kèm log. Ở mỗi tick, nếu `pauseReasons` chứa `.screenLocked`, đọc `CGSessionCopyCurrentDictionary()["CGSSessionScreenIsLocked"]`. Nếu khoá đã hết, gọi `resume(.screenLocked)` và ghi `reminder.resume_fallback reason=screenLocked`. Làm tương tự cho `displayAsleep` với `CGDisplayIsAsleep(CGMainDisplayID())`. Nếu dòng `resume_fallback` này từng xuất hiện trong log, đó sẽ là bằng chứng thông báo bị mất.

Ngoài sandbox, khoá đọc đúng: `locked=1` lúc 13:59, khi màn hình đang khoá từ 13:56:45. Bản thử trong sandbox ký ad-hoc bị crash lúc khởi động (exit 133, lỗi của cách đóng gói thử, không phải của API). Vì vậy **chưa xác nhận được API này đọc được trong App Sandbox**. Session sửa phải kiểm tra điều đó trước, và bỏ phòng thủ nếu API không đọc được.

### Kiểm trên máy (không làm được bằng unit test)

1. Bật nhắc 2 phút, xác nhận bằng log `reminder.changed … enabled=true`. Dùng máy và thấy `reminder.fired kind=interval` sau khoảng 2–2,5 phút.
2. Khoá màn hình, để màn hình tắt và máy tự ngủ, rồi mở khoá. Log phải có đủ `pause` của `screenLocked`, `displayAsleep`, `systemAsleep`, rồi `resume` từng lý do và `counting=true` ở lần cuối. Sau đó nhắc interval bắn khoảng 2 phút sau khi mở khoá, và không có `tick_late` sau lần ngủ đó.
3. Lặp lại một lần khoá không ngủ.

## Tình trạng app đang chạy

Tôi không đổi gì: chỉ đọc log, chạy `sample` và ba lần attach lldb chỉ đọc. App có thể được khởi động lại hoặc cài lại khi supervisor cho phép, vì tôi không cần thêm gì từ tiến trình này. Lưu ý: màn hình đang khoá từ 13:56:45, nên phép thử 5 phút của p04 sẽ không bắn cho tới khi mở khoá.

## Câu hỏi còn mở

- Ai đã tắt nhắc 2 phút trong khoảng 12:04:49–12:21:14: script AX `ctl.sh` của p04 hay operator? p04 đang kiểm tra.
- `CGSessionCopyCurrentDictionary` có đọc được trạng thái khoá trong App Sandbox không? Cần thử trên bản build thật trước khi thêm phòng thủ.
