# Cook: chạy nhắc nhở và tab Cài đặt "Nhắc nhở"

Ngày 2026-12-02. Nhánh `feat/reminder-runner-and-settings` từ main 3511b8e, worktree
`/Users/onedayin20902/personal/os-widget-reminder-runner-and-settings`. Phase "App wiring and Settings UI"
của kế hoạch Local reminders. Chưa merge; review và merge do session sau làm.

## Kết quả

App nay tự bắn nhắc nhở khi đang chạy và cửa sổ Cài đặt có hai tab "Kết nối" và "Nhắc nhở". Bốn commit:

- `72097d5 feat(reminders)`: helper thuần trong OSWidgetKit và test.
- `0d1ee8f feat(app)`: `ReminderRunner`, `AppEnvironment.reminders`, khởi động trong `AppDelegate`.
- `341a16f feat(settings)`: hai tab và `RemindersSettingsView`.
- `8e2fcda feat(menu)`: mục "Nhắc nhở" riêng trong "Popup tự mở".

## Thay đổi theo file

- `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift` (mới): kiểu thuần quyết
  định nhắc nhở nào bắn. Gồm `ActiveUseClock` cho nhắc theo thời gian dùng máy và kiểm tra theo giờ với
  `lastDailyCheck` riêng. `tick` gọi `clock.tick` rồi `clock.due` với cùng một thời điểm. Một giờ hẹn trong
  `(lastDailyCheck, now]` bắn một lần nếu trễ không quá cửa sổ nhắc bù; trễ không quá 60 giây luôn bắn, để timer
  hơi muộn vẫn bắn khi đã tắt nhắc bù. `update` trả các lần bắn đã tới hạn theo danh sách cũ, chỉ cho nhắc nhở
  còn tồn tại và còn bật, nên nhắc nhở mới thêm hay vừa sửa không bắn bù cho giờ đã qua.
- `.../Reminders/ScheduleSummary.swift` (mới): `Schedule.summary` ("Mỗi 20 phút dùng máy", "14:00 · T2–T6",
  "Hằng ngày", "T7, CN"), `displayWeekdays`, `weekdayLabel`.
- `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/ReminderSchedulerTests.swift` (mới): 20 test, gồm bắn sau
  20 phút dùng máy, giờ hệ thống nhảy tới không tính là dùng máy, nghỉ trước khi khoá máy được tính, bắt kịp
  trong cửa sổ, bỏ qua khi quá cửa sổ, nhắc bù = 0, không bắn bù giờ trước khi app chạy, đồng hồ bị chỉnh lùi,
  sửa/xoá/tắt nhắc nhở, và văn bản tóm tắt.
- `apps/macos/App/Reminders/ReminderRunner.swift` (mới):
  - Timer 30 giây, `tolerance = 5`, ở chế độ `.common` (`:66`). Mỗi tick đưa `ActiveUseClock.systemIdleSeconds()` vào
    và cũng kiểm tra nhắc nhở theo giờ.
  - Pause khi `willSleep`, `screensDidSleep` và `com.apple.screenIsLocked` (`:55-57`), với
    `idleSeconds: systemIdleSeconds()`. Resume khi `didWake`, `screensDidWake` và `com.apple.screenIsUnlocked`
    (`:58-60`). Resume cũng chạy kiểm tra theo giờ, đây là chỗ nhắc bù khi máy thức (`:97`).
  - Đặt lại lịch theo giờ: `checkDaily` (`:102`) và `scheduleDailyTimer` (`:107`) chạy khi bắn, khi máy thức,
    khi có `NSSystemClockDidChange` hoặc đổi múi giờ (`:63-64`).
  - Bộ đếm dùng máy chạy trên `ContinuousClock`: đồng hồ này vẫn chạy trong lúc máy ngủ và không bị ảnh hưởng
    khi chỉnh giờ hệ thống, nên giờ nhảy tới không bao giờ được tính là dùng máy. Khi còn ít nhất một nhắc nhở
    theo thời gian dùng máy đang bật, runner giữ `beginActivity(.userInitiatedAllowingIdleSystemSleep)` (`:167`)
    để App Nap không kéo giãn tick. Tick trễ hơn 90 giây (không do pause) ghi `reminder.tick_late gap_s=…`.
  - Theo dõi store bằng `withObservationTracking` trên `reminders` và `settings` (`:128`). Khi đổi
    (`remindersChanged`, `:142`): sửa tiêu đề hoặc nội dung gọi `updateReminderItem`, xoá gọi
    `removeReminderItem`, ngưỡng mới áp dụng ngay.
  - Log chỉ có `reminder.fired kind=interval|daily id=…`, không có tiêu đề hay nội dung.
- `apps/macos/App/AppEnvironment.swift`: thêm `reminders: ReminderStore` (`.live()`; App Group, nếu không có
  thì giữ trong bộ nhớ).
- `apps/macos/App/AppDelegate.swift:42`: tạo và chạy runner sau `PopupController`.
- `apps/macos/App/Settings/SettingsWindow.swift:56`: `NSTabViewController` kiểu toolbar với "Kết nối"
  (biểu tượng network) và "Nhắc nhở" (biểu tượng bell). Cửa sổ giữ tiêu đề "Cài đặt What's up". `SettingsView` và
  `SettingsModel` không đổi. Khi mở lại, tab Kết nối được dựng lại như trước, nên các chỉnh sửa chưa lưu bị bỏ.
- `apps/macos/App/Settings/RemindersSettingsView.swift` (mới): danh sách gồm công tắc bật, tiêu đề, tóm tắt
  lịch, nút sửa và xoá (bấm đúp cũng mở form sửa), nút "Thêm nhắc nhở…", và hai ngưỡng (1–60 phút; 0–240 phút,
  có ghi chú "0 = không nhắc bù"). Sheet thêm/sửa có tiêu đề, nội dung nhiều dòng, chọn kiểu lịch, số phút có
  stepper hoặc giờ kèm nút T2…CN, và thông báo lỗi từ `ReminderValidationError.message`.
- `apps/macos/App/MenuBar/StatusMenu.swift:11,36`: `kinds(in:)` lấy theo `popupKey`. `reminder` luôn có trong danh
  sách và hiện với tên "Nhắc nhở".

## Kiểm tra

- `swift test` (qua heavy-run lock): 458 test trong 43 suite đều qua (trước đó 438 test, thêm 20). Không có test
  chập chờn.
- `xcodegen generate` cùng `xcodebuild` Debug và Release (qua lock): đều BUILD SUCCEEDED. Các file đã sửa không
  sinh cảnh báo mới; cảnh báo duy nhất còn lại là ba cảnh báo có sẵn trong `CompactVocabView.swift`. Đã xoá
  derived data và gỡ mọi đăng ký LaunchServices của bản build (`lsregister -dump` không còn đường dẫn nào trong
  scratch). `pluginkit` vẫn chỉ có đúng một plug-in, là bản trong /Applications.
- `git grep -n "eventType: .null" -- apps/macos` không ra kết quả nào.
- Không chạy app, không chạm vào `store.json` hay `reminders.json` thật.

## Render offscreen

Harness nằm ngoài repo, trong scratchpad, đã xoá sau khi dùng. Nó dùng `ReminderStore(location: nil)`, `AppConfig`
với suite riêng và `KeychainTokenStore` với service giả. Ảnh được render ở chế độ sáng và tối:

- Cửa sổ có tab, ở tab Kết nối: thanh toolbar có hai tab, bốn trường và nút "Lưu" giống form hiện tại.
- Tab Nhắc nhở với hai nhắc nhở: "Nhìn xa 6 m / Mỗi 20 phút dùng máy" đang bật, "Uống nước / 14:00 · T2–T6" đang
  tắt nên mờ hơn. Danh sách xen màu dòng, nút sửa và xoá ở bên phải. Ở bản đầu, ghi chú "0 = không nhắc bù" bị
  xuống dòng hoặc cắt chữ "phút"; đã sửa bằng cách chuyển ghi chú xuống dưới ô nhập.
- Danh sách trống hiện "Chưa có nhắc nhở nào.".
- Form theo thời gian dùng máy có lỗi "Tiêu đề không được để trống." màu đỏ. Form theo giờ có lỗi "Chọn ít nhất
  một ngày trong tuần." và bảy nút T2…CN. Form theo giờ hợp lệ có T2–T6 được chọn.
- Chữ và nền đọc rõ ở cả hai chế độ. Vì cửa sổ offscreen không phải cửa sổ key, công tắc đang bật và các nút ngày
  đã chọn hiện màu xám thay vì màu nhấn. Ở chế độ sáng, ngày đã chọn chỉ đậm hơn một chút.

## Lệch so với phase

- Dùng một timer cho lần bắn theo giờ sớm nhất thay vì mỗi nhắc nhở một timer. Kết quả như nhau và đơn giản hơn;
  tick 30 giây cũng kiểm tra nhắc nhở theo giờ để phòng trường hợp timer bị lỡ.
- Bộ đếm dùng máy chạy trên đồng hồ đơn điệu thay vì `Date()`. Cách này xử lý `NSSystemClockDidChange` cho bộ đếm
  ngay từ thiết kế. Khi giờ đổi, runner chỉ cần kiểm tra lại và đặt lại lịch theo giờ.
- Lần bắn theo giờ trễ không quá 60 giây vẫn bắn kể cả khi nhắc bù = 0, vì đó là timer muộn chứ không phải lần bị lỡ.
- Mục "Nhắc nhở" luôn hiện trong menu, kể cả trước lần bắn đầu tiên, để người dùng có thể tắt trước.

## Phase 4 cần kiểm tra trên máy

- Nhắc nhở 1 phút bắn trong khoảng 90 giây dùng máy, hiện popup và đúng một dòng. Nhắc theo giờ bắn đúng giờ.
- Nhắc bù khi máy thức. Khoá màn hình, tắt màn hình và ngủ máy có reset bộ đếm theo ngưỡng.
  `com.apple.screenIsLocked/Unlocked` có tới được app chạy trong sandbox không.
- Log không có `reminder.tick_late` khi dùng máy bình thường, tức là App Nap không kéo giãn tick.
- Màu nhấn của công tắc và nút ngày khi cửa sổ là key. Sheet mở được trong tab. Cửa sổ đổi kích thước khi
  chuyển tab. Bấm Lưu ở tab Kết nối vẫn hoạt động.
- Mục "Nhắc nhở" trong "Popup tự mở" chỉ chặn nhắc nhở.

## Câu hỏi chưa giải quyết

Không có.
