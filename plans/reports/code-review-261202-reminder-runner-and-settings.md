# Review: chạy nhắc nhở và tab Cài đặt "Nhắc nhở"

Ngày 2026-12-02. Nhánh `feat/reminder-runner-and-settings` (72097d5, 0d1ee8f, 341a16f, 8e2fcda, abfb2aa) so với
main 3511b8e, theo phase "App wiring and Settings UI" của kế hoạch Local reminders. Kết luận: **đạt, đã merge**
sau hai bản sửa lỗi về tạm dừng bộ đếm và nhắc bù.

## Kết quả

- Sửa 2 lỗi trên nhánh, mỗi lỗi có test hỏng trước khi sửa:
  - `5c415ea fix(reminders): keep the use count paused until the screen is unlocked`
  - `459c2c3 fix(reminders): catch up a time passed while asleep only within the window`
- Merge `a457a7d` (`--no-ff`). Đánh dấu xong: `d33a12c`.
- `swift test` trên main sau merge: 464 test trong 43 suite qua (458 của cook + 6 test mới của review). Không có
  test chập chờn.
- `xcodegen generate` cùng `xcodebuild` Release: BUILD SUCCEEDED. Cảnh báo duy nhất là ba cảnh báo có sẵn trong
  `CompactVocabView.swift`; các file của phase này không sinh cảnh báo. Đã gỡ đăng ký LaunchServices của bản build,
  xoá derived data; `pluginkit -m` còn đúng một plug-in, bản trong /Applications.
- `git grep -n "eventType: .null" -- apps/macos` rỗng. Commit message, comment và tên test không chứa ID của plan,
  phase hay quyết định nào.

## Lỗi đã sửa

**1. Màn hình bật lại khi còn khoá làm bộ đếm chạy tiếp.** Mọi nguồn resume (`didWake`, `screensDidWake`,
`screenIsUnlocked`) đều gọi cùng một `resume`, nên khi màn hình khoá bị bật sáng (chạm chuột, thông báo) bộ đếm chạy
lại trong lúc vẫn khoá. Thời gian ở màn hình khoá bị tính là dùng máy, và một lần nghỉ bị cắt đôi có thể mất: khoá
lúc 0', màn hình tắt, chạm chuột ở 3', mở khoá ở 7', ngưỡng 5 phút thì lần resume ở 3' đo 3 phút (chưa reset) rồi các
tick sau đó cộng thêm thời gian ở màn hình khoá, nên lần nghỉ 7 phút không reset bộ đếm (trái AC2). Sửa:
`ReminderScheduler` giữ tập lý do tạm dừng (`screenLocked`, `displayAsleep`, `systemAsleep`) và chỉ resume khi tập
rỗng (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift:86-101`); runner truyền đúng lý
do (`apps/macos/App/Reminders/ReminderRunner.swift:55-60`). Lần nghỉ được đo từ lần input cuối trước lần pause đầu
tiên tới lúc mở khoá. Test `displayWakingWhileLockedKeepsTheCountPausedUntilUnlock` hỏng 3 chỗ trước khi sửa.

Câu hỏi thứ hai của brief, pause không có resume tương ứng: thức dậy (`didWake`) xoá cả `systemAsleep` lẫn
`displayAsleep` (`:100`), nên mất một thông báo `screensDidWake` không làm bộ đếm dừng mãi (test
`wakingFromSleepAlsoEndsADisplaySleep`). Còn một phụ thuộc: lý do `screenLocked` chỉ được xoá bởi
`com.apple.screenIsUnlocked`. Hai thông báo khoá/mở khoá đi cùng một kênh distributed, nên hoặc tới cả hai hoặc không
tới cái nào; phase 4 phải xác nhận trên máy rằng cả hai tới được app trong sandbox.

**2. Quy tắc 60 giây biến lần thức dậy thành nhắc bù khi cửa sổ nhắc bù là 0.** `dailyDue` luôn dùng
`max(catchUp, 60 s)`, nên với nhắc bù = 0, giờ hẹn 14:00 mà máy ngủ từ 13:55 tới 14:00:30 vẫn bắn khi thức dậy. Đó là
lần bị lỡ trong lúc ngủ, không phải timer trễ. Sửa (`ReminderScheduler.swift:86-101`, `:122-125`): khi sắp ngủ,
scheduler kiểm tra các giờ hẹn tới lúc đó (bắn trước khi ngủ) rồi đánh dấu đang ngủ. Cho tới khi thức, mọi kiểm tra
(kể cả timer theo giờ hay tick 30 giây chạy trước thông báo `didWake`) chỉ dùng đúng cửa sổ nhắc bù. Khi thức, cũng
áp dụng cửa sổ đó. Lúc máy thức bình thường, quy tắc 60 giây giữ nguyên cho timer trễ. Bốn test mới: thức sau 30 giây
với nhắc bù = 0 không bắn; timer chạy trước thông báo thức vẫn tính là thức; thức trong cửa sổ bắn đúng một lần;
giờ hẹn vừa tới lúc sắp ngủ bắn trước khi ngủ. Cả bốn test hỏng trước khi sửa.

## Hai lệch do review quyết định

- **Bộ đếm chạy trên `ContinuousClock`: đúng.** `ContinuousClock` vẫn chạy khi máy ngủ, nên thời gian ngủ nằm trong
  khoảng `resume - pausedAt` và được tính là nghỉ (`ActiveUseClock.swift:105`). Đồng hồ này không đổi khi chỉnh giờ hệ
  thống, nên chỉnh giờ tới không cộng thêm thời gian dùng máy và chỉnh lùi không làm mất số đã đếm (test
  `wallClockJumpForwardIsNotCountedAsUse`; mutation dùng `now` thay `uptime` làm test này hỏng). Hành vi pause và
  nghỉ của phase 1 giữ nguyên, vì `ActiveUseClock` chỉ đo hiệu hai mốc.
- **Bắn trễ tới 60 giây khi nhắc bù = 0: giữ, nhưng chỉ khi máy thức.** Đây là lỗi 2 ở trên, đã sửa.

## Từng điểm kiểm tra

- **Timer 30 giây** (`ReminderRunner.swift:66-71`): `tolerance = 5`, chế độ `.common` nên vẫn chạy khi menu hay
  sheet đang mở. Mọi thứ chạy trên main actor (class `@MainActor`, callback dùng `MainActor.assumeIsolated` trên
  queue `.main`). `isolated deinit` (`:41`) huỷ hai timer, gỡ mọi observer và kết thúc activity; closure đều giữ
  `weak self`. App Nap: `beginActivity(.userInitiatedAllowingIdleSystemSleep)` (`:167`) chỉ giữ khi còn ít nhất
  một nhắc nhở theo thời gian dùng máy đang bật, không chặn màn hình hay máy ngủ. Cái giá là cả app không bị App Nap
  trong lúc đó; với một app menu bar ít việc thì chấp nhận được, nhưng phase 4 nên xem Energy Impact.
- **Theo giờ:** đặt lại timer sau mỗi lần bắn, khi thức, khi đổi giờ hệ thống và múi giờ (`:63-64`, `:102-117`).
  `lastDailyCheck` tiến lên ở mỗi kiểm tra (`ReminderScheduler.swift:135`), nên mỗi giờ hẹn bắn tối đa một lần;
  mutation bỏ dòng này làm 5 test hỏng. Sau khi khởi động lại app, `lastDailyCheck` bắt đầu từ lúc chạy (`:55`), nên
  không bắn bù giờ trước khi app chạy (đúng Non-goals) và không bao giờ bắn hai lần. Chỉnh giờ lùi qua một giờ hẹn thì
  giờ đó bắn lại khi tới lần nữa; hợp lý vì đồng hồ thật sự đi qua giờ đó hai lần.
- **Sửa trực tiếp:** `withObservationTracking` trên `reminders` và `settings` (`ReminderRunner.swift:129`) đăng ký
  lại trước khi xử lý, nên nhiều thay đổi liền nhau đều được đọc. Sửa tiêu đề/nội dung gọi `updateReminderItem`
  (`:152`), xoá gọi `removeReminderItem` (`:148`); `setReminders` của phase 1 reset bộ đếm của nhắc nhở đã sửa, còn
  nhắc theo giờ chỉ bắn ở giờ sau thời điểm sửa (test `newReminderDoesNotFireForATimeAlreadyPassed`). Nhắc nhở tắt
  không bao giờ bắn: scheduler bỏ nó, và `fire` kiểm lại `enabled` từ store (`:182`).
- **Đường bắn:** chỉ `store.fireReminder(id:title:text:)` (`:183`); log `reminder.fired kind=… id=…` không có tiêu
  đề hay nội dung (`:184`).
- **Cài đặt:** tab "Kết nối" là `SettingsView`/`SettingsModel` cũ, không đổi một dòng, rộng 460
  (`App/Settings/SettingsWindow.swift:152`), nút Lưu vẫn là `model.save` với phím mặc định. Mở lại cửa sổ dựng lại
  tab Kết nối như trước. Tab "Nhắc nhở" rộng 520 và cửa sổ đổi kích thước theo tab (`sizingOptions =
  .preferredContentSize`). Lỗi trong sheet lấy từ `ReminderValidationError.message`
  (`App/Settings/RemindersSettingsView.swift:296`). Stepper dùng `Schedule.activeUseMinutes` (`:228`),
  `ReminderSettings.breakMinutesRange` (`:101`) và `catchUpMinutesRange` (`:109`); số gõ tay ngoài khoảng được
  `ReminderSettings.init` kẹp lại. Thứ tự ngày T2…T7, CN map sang `Calendar` 2…7, 1 đúng
  (`OSWidgetKit/Sources/OSWidgetKit/Reminders/ScheduleSummary.swift:7-11`).
- **Menu trạng thái:** `kinds(in:)` lấy `popupKey` (`App/MenuBar/StatusMenu.swift:31`); `reminder` luôn có trong
  danh sách (`:11`) với tên "Nhắc nhở" (`:37`). Bật/tắt gọi `store.setPopup(kind:)` với key đó (`:92`), đúng
  setting mà `PopupPolicy` đọc qua `item.popupKey` (`PopupPolicy.swift:83`).

## Mutation

Mỗi mutation làm ít nhất một test của `ReminderSchedulerTests` hỏng, sau đó đã khôi phục (`git status` sạch):

| Mutation | Test hỏng |
|---|---|
| `dailyDue` không cập nhật `lastDailyCheck` | `dailyReminderFiresAtItsTimeOnce`, `clockSetBackwardsFiresNothingThenFiresAgainAtTheTime`, `newReminderDoesNotFireForATimeAlreadyPassed` và 2 test mới |
| `update` không lọc nhắc nhở đã xoá hoặc tắt | `updateDropsADueFireOfADeletedOrDisabledReminder` |
| Bộ đếm dùng `now` thay `uptime` | `wallClockJumpForwardIsNotCountedAsUse` |

## Render offscreen

Harness SwiftPM trong scratchpad, ngoài repo, đã xoá sau khi dùng; dùng `ReminderStore(location: nil)`, `AppConfig`
với suite riêng và `KeychainTokenStore` với service giả. Đã xem từng ảnh ở chế độ sáng và tối:

- Tab Kết nối: thanh toolbar hai tab, bốn trường và nút "Lưu" như form cũ.
- Tab Nhắc nhở: "Nhìn xa 6 m / Mỗi 20 phút dùng máy" bật, "Uống nước / 14:00 · T2–T6" tắt và mờ; nút sửa, xoá; hai
  ngưỡng 5 và 60 phút, ghi chú "0 = không nhắc bù" nằm gọn dưới ô. Danh sách trống hiện "Chưa có nhắc nhở nào.".
- Sheet thêm có lỗi đỏ "Tiêu đề không được để trống."; sheet sửa theo giờ có 14:00 và bảy nút T2…CN.
- Chữ đọc rõ ở cả hai chế độ. Vì cửa sổ offscreen không phải key, công tắc bật và các ngày đã chọn hiện xám, ở chế
  độ tối gần như không phân biệt được ngày đã chọn; phải xem lại khi cửa sổ là key.

## Phase 4 phải kiểm trên máy

- Nhắc nhở 1 phút bắn trong khoảng 90 giây dùng máy, hiện popup và đúng một dòng; nhắc theo giờ bắn đúng giờ.
- `com.apple.screenIsLocked` và `com.apple.screenIsUnlocked` cùng tới app trong sandbox (log khi khoá/mở khoá); nếu
  chỉ tới một cái thì bộ đếm có thể dừng mãi.
- Khoá màn hình, để màn hình tắt rồi chạm chuột cho sáng lại, đợi quá ngưỡng rồi mở khoá: bộ đếm về 0.
- Ngủ máy qua một giờ hẹn: trong cửa sổ thì bắn một lần khi thức; nhắc bù = 0 thì không bắn.
- Không có `reminder.tick_late` khi dùng máy bình thường; Energy Impact của app chấp nhận được khi activity chống
  App Nap đang giữ.
- Ngày đã chọn và công tắc có màu nhấn khi cửa sổ là key, nhất là ở chế độ tối; sheet mở trong tab; cửa sổ đổi
  kích thước khi chuyển tab; Lưu ở tab Kết nối vẫn chạy.
- Mục "Nhắc nhở" trong "Popup tự mở" chỉ chặn nhắc nhở.

## Ghi chú

- `lsregister -dump` còn các mục cũ dưới scratchpad của session khác (đường dẫn `Debug/OSWidget.app`, `dd2`,
  `-main`, `-p04`), không phải của bản build này nên review không gỡ.

## Câu hỏi chưa giải quyết

Không có.
