# Cook: sửa các follow-up của nhắc nhở cục bộ

Ngày 2026-12-02. Nhánh `fix/reminder-follow-ups`, worktree `/Users/onedayin20902/personal/os-widget-reminder-follow-ups`, từ main `e1787c6`. Một session làm cả việc sửa lẫn tự review (theo quyết định của operator, không có session review riêng).

## Kết quả từng mục

| Mục | Kết quả | Commit |
|---|---|---|
| a. Nhắc interval bắn sớm tới một tick | Đã sửa | `701ea84` |
| b. Popup mất announcement khi hai cái đến cùng lượt | Đã sửa | `2448d51` |
| c. Widget in markdown thô | Đã sửa | `e387b45` |
| d. Khoá popup `reminder` có thể trùng kind server | Đã sửa, có migration | `7d05756` |
| e. Test hỏng khi máy tải nặng | Không tái hiện, không đổi gì | không có |
| f. Chọn thứ khó phân biệt khi cửa sổ không key | Đã sửa | `9033f9e` |
| g. Phòng thủ mất thông báo mở khoá | Đã sửa (probe xác nhận đọc được khi khoá thật) | `4168678` |
| h. Mục LaunchServices cũ | Đã gỡ 105 mục | không có (ngoài repo) |

Tài liệu: `b270cb8` cập nhật `docs/architecture.md`.

### a. Đếm từ lúc nhắc được thêm hay sửa

- Nguyên nhân: `setReminders` đặt bộ đếm về 0, nhưng tick sau cộng cả quãng từ tick trước, gồm phần trước lúc thêm.
- Sửa: mỗi nhắc mới hoặc vừa đổi nhớ `countsFrom`, là thời điểm (uptime) nó được thêm. `count(until:)` chỉ cộng phần sau `max(countedUntil, countsFrom)`. Nhắc khác giữ nguyên bộ đếm. `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift:54-68` và `:140-150`. `ReminderScheduler.update` nhận thêm `uptime` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift:80`), và runner truyền `uptime()` (`apps/macos/App/Reminders/ReminderRunner.swift:177`).
- Test mới: `reminderAddedBetweenTicksCountsOnlyUseAfterItWasAdded` và `reminderEditedWhilePausedCountsFromTheResume` (`ReminderCoreTests`), `intervalReminderEnabledBetweenTicksFiresAfterItsFullInterval` (`ReminderSchedulerTests`). Trước khi sửa, test không biên dịch được vì chưa có tham số `at:`/`uptime:`. Khi khôi phục cách đếm cũ (`let from = countedUntil`), hai test hỏng: nhắc thêm ở 75 giây có 30 giây thay vì 15, và bắn ở 120 giây thay vì 150. Nhắc 2 phút bật lúc 55 giây bắn ở tick 150 thay vì 180.
- Test cũ phải sửa: chỉ thêm đối số `at:`/`uptime:` vào các lời gọi `setReminders` và `update` (`ReminderCoreTests`, `ReminderSchedulerTests`, `ReminderDiagnosticsTests`). Thời điểm truyền vào trùng với tick cuối, nên kỳ vọng của các test này không đổi.

### b. Không mất announcement

- Nguyên nhân: Observation chỉ báo một lần cho mỗi lần đăng ký. Hai `announce` trong cùng lượt, trước khi `Task` của `onChange` chạy, nên observer chỉ đọc được `announcement` cuối.
- Sửa: `ItemStore` giữ 32 announcement gần nhất (`announcements(after:)`). `Announcement.combined` gộp nhiều cái thành một lô: serial cuối, mỗi mục một lần, bản mới nhất, xếp mới nhất trước, đúng như một vòng sync có nhiều mục. `AnnouncementReader` trả về mọi announcement sau serial đã đọc. Xem `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift:155-176` và `:417-450`. `PopupController` (`apps/macos/App/Popup/PopupController.swift:64-71`) và `MenuBarController` (phần tô sáng mục mới khi danh sách đang mở, cùng lỗi; `apps/macos/App/MenuBar/MenuBarController.swift:178-191`) dùng reader.
- Test: `twoAnnouncementsInOneTurnReachTheReaderTogether` chứng minh cơ chế. Một `withObservationTracking`, một vòng sync và một lần nhắc bắn cho đúng một `onChange`. Reader vẫn trả cả hai mục, và `PopupPolicy` cho `othersCount == 1`. Thêm ba test cho reader, cho `combined` và cho giới hạn 32. Khi đột biến reader để chỉ lấy announcement cuối (`suffix(1)`), test hỏng 3 kỳ vọng.

### c. Chữ đọc được trong thẻ rút gọn

- Chỗ hiện nội dung ở dạng một dòng hay rút gọn chỉ có `CompactCardView.detail`. Hàm này được dùng ở các view rút gọn và ở `HeroItem` của widget (`apps/macos/Widget/ItemsWidgetView.swift:137`). Các hàng thu gọn của danh sách, cửa sổ chi tiết, hàng phụ của widget và dòng chào của popup chỉ hiện tiêu đề, nguồn và tuổi. `summary` là chữ thường theo hợp đồng. View markdown đầy đủ giữ nguyên.
- Sửa: thêm `Markdown.plainText` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Cards/Markdown.swift:27-34`) dùng cùng tuỳ chọn phân tích với `attributed`. Ký hiệu bị bỏ, chữ được giữ, liên kết hiện nhãn, ảnh hiện chữ thay thế, ảnh không có chữ thay thế thì không hiện gì (bỏ ký tự U+FFFC), HTML thô giữ nguyên. `detail` dùng hàm này cho chữ của notification và block `text` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Cards/Compact/CompactCardView.swift:45-71`). `heading` vốn được vẽ nguyên văn nên giữ nguyên.
- Test mới: `reminderTextShowsWithoutMarkdownMarkers` và `headingAndSummaryKeepTheirCharacters`. Test cũ sửa vì hành vi đổi có chủ ý: `notificationUsesFirstLineOfTextAsTyped` đổi tên thành `notificationUsesFirstLineOfTextAsPlainText`, kỳ vọng `Họp lúc 15:00` và `Chi tiết <b>x</b>`; `genericUsesFirstHeadingOrTextAndSkipsOtherBlocks` kỳ vọng `Đã deploy thành công.`. Khi đột biến cho `detail` trả chữ thô, 3 test hỏng.

### d. Công tắc popup riêng cho nhắc nhở

- Không bỏ được chỗ trùng mà vẫn giữ khoá đã lưu: khoá `reminder` nằm chung tập `disabled_kinds` với tên kind server, nên một kind server tên `reminder` luôn dùng chung nó. Vì vậy khoá đã lưu đổi, kèm migration.
- Sửa: `PopupKey` (`.kind(String)` hoặc `.localReminders`). `PopupSettings` có trường riêng `remindersEnabled`, lưu là `reminders_enabled` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/PopupSettings.swift:1-87`). `Item.popupKey` trả về `PopupKey` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Model/Item.swift:66`). `StatusMenu` dùng `PopupKey` (`apps/macos/App/MenuBar/StatusMenu.swift:11-41`, `:94-97`).
- Migration: file chưa có `reminders_enabled` mà có `reminder` trong `disabled_kinds` được đọc thành `remindersEnabled = false`, và `reminder` rời tập kind. Việc này an toàn vì server chỉ nhận `notification`, `vocab`, `generic` (`crates/envelope/src/parse.rs:86-93`), nên `reminder` trong file cũ chỉ có thể do công tắc cục bộ ghi. Khi trường đã có, `reminder` trong `disabled_kinds` là một kind server bình thường. Lần lưu kế tiếp ghi trường mới.
- Test mới: `serverKindNamedReminderDoesNotShareTheLocalSwitch` (trước khi sửa hai bên dùng chung một khoá; đột biến cho dòng cục bộ trả `.kind("reminder")` làm 3 test hỏng); `legacyReminderEntryMovesToTheLocalSwitch` (tắt và bật); `storedFieldWinsAndReminderIsThenAServerKind`; `legacyStoreFileKeepsTheReminderSwitchOffAcrossASave`, test này ghi một `store.json` dạng cũ, nạp, lưu, nạp lại và đọc JSON đã ghi. Đột biến bỏ migration làm 2 test hỏng (5 kỳ vọng). Test cũ sửa vì hành vi đổi có chủ ý: `popupKeyIsReminderForLocalItemsAndKindOtherwise` đổi tên thành `popupKeyIsTheLocalSwitchForLocalItemsAndKindOtherwise` và kỳ vọng `PopupKey`; `reminderToggleSilencesOnlyReminders` dùng `set(.localReminders, enabled: false)` thay `setKind("reminder", …)`.
- Lưu ý khi quay về bản cũ: bản cũ bỏ qua `reminders_enabled`. Nếu operator đã tắt popup nhắc nhở sau khi cài bản này rồi khôi phục bản sao lưu, bản cũ sẽ coi nhắc nhở là đang bật.

### e. Test chập chờn khi tải nặng

Không tái hiện được, nên không đổi gì.

- Vòng 1, qua `heavy-run.sh`: 5 lần chạy đủ bộ test, mỗi lần có hai lần chạy lọc (`SyncEngine|RealtimeSignal|CircuitBreaker|RequestBudget|ActionInbox|WidgetReload|StoreApply|Reminder`) lặp song song, với scratch path riêng. Load khoảng 4. Cả 5 lần đều đạt 492/492.
- Vòng 2, qua `heavy-run.sh`: 10 lần chạy đủ, mỗi lần có hai lần chạy lọc lặp song song và 30 tiến trình `yes` trên máy 10 nhân. Load 1 phút lúc bắt đầu từ 28 đến 87, load 5 phút lên tới 47. Cả 10 lần đều đạt 492/492. Khoảng 120 lần chạy lọc song song cũng không có test nào hỏng.
- Tổng cộng 15 lần chạy đủ và khoảng 240 lần chạy lọc, không có tên test hỏng nào để ghi lại. Mọi tiến trình `yes` và vòng lặp đã dừng (`pgrep -x yes` trả về 0).

### f. Chọn thứ trong sheet nhắc nhở

- Render offscreen (`NSHostingView` trong cửa sổ ngoài màn hình, `controlActiveState` `.key` hoặc `.inactive`, sáng và tối). Trước khi sửa: khi cửa sổ không key, T2/T4/T6 đã chọn chỉ là xám đậm hơn một chút so với T3/T5. Ở chế độ tối gần như không phân biệt được. Khi key, chúng có màu xanh rõ.
- Sửa: `WeekdayToggleStyle` (`apps/macos/App/Settings/RemindersSettingsView.swift:240`, `:301-321`). Thứ đã chọn là chip tô màu accent với chữ trắng đậm; thứ chưa chọn là chip xám nhạt có viền. Style không phụ thuộc trạng thái key, và có trait `isSelected` cho accessibility.
- Sau khi sửa: ở cả bốn ảnh (sáng/tối × key/không key), thứ đã chọn tách hẳn khỏi thứ chưa chọn. View nằm ở target app nên không có unit test.

### g. Phòng thủ mất thông báo mở khoá

- Probe: app sandbox tối thiểu, ký ad-hoc, chỉ có entitlement `com.apple.security.app-sandbox`, bundle id `local.probe.sessionlock`, ở scratch ngoài repo. Probe chạy được trong sandbox (`APP_SANDBOX_CONTAINER_ID` có giá trị, container được tạo). `CGSessionCopyCurrentDictionary` trả về dict 11 key, `on_console=true`, và cờ `CGSSessionScreenIsLocked` vắng mặt khi đang mở khoá. Mình không tự khoá màn hình. Lần khoá thật lúc 22:33:34: ngay khi nhận `com.apple.screenIsLocked`, probe đọc được `locked=true` (13 key, 2 giây sau là 14 key), và các lần đọc mỗi 10 giây sau đó vẫn là `locked=true` cho tới khi máy ngủ. Vì vậy API này đọc đúng trạng thái khoá trong App Sandbox, và cờ đã được đặt lúc thông báo khoá tới. Probe đã dừng. Nó để lại thư mục `~/Library/Containers/local.probe.sessionlock`; Terminal không xoá được, operator xoá trong Finder.
- Mã: `LockFallback` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/LockFallback.swift`) là hàm quyết định thuần. Khi khoá là lý do tạm dừng duy nhất, cần hai lần đọc liền nhau là "không khoá" mới gỡ, để một tick rơi giữa thông báo khoá và lúc phiên cập nhật cờ không gỡ một lần khoá vừa bắt đầu. Phiên không ở console được coi là khoá. Runner đọc trạng thái mỗi tick khi `isPausedOnlyByLock`, ghi `reminder.resume_fallback reason=screenLocked` rồi gọi `resume(.screenLocked)` (`apps/macos/App/Reminders/ReminderRunner.swift:93-97`). Có 5 test trong `LockFallbackTests`. Đột biến bỏ điều kiện "chỉ khoá" làm 1 test hỏng; đột biến cần một lần đọc thay hai làm 3 test hỏng.
- Quyết định: giữ commit g, vì probe đã xác nhận đọc được khi khoá thật.

### h. Mục LaunchServices cũ

- Trước: `lsregister -dump` có 154 đường dẫn bundle của app này (`OSWidget.app`, `What's up.app` và `OSWidgetWidget.appex` bên trong). Trong đó 105 đường dẫn không còn trên đĩa. Mục `What's up.app` trong các thư mục build cũ là cùng một app sau khi đổi tên file, nên mình gỡ cả chúng.
- Đã chạy `lsregister -u` cho cả 105 đường dẫn. Sau đó không còn mục nào trỏ tới đường dẫn không tồn tại. `/Applications/What's up.app` không bị đụng.
- Còn lại 49 mục, đều tồn tại: `/Applications/What's up.app` cùng appex của nó, và 47 đường dẫn build trong scratch của các session khác (`/private/tmp/claude-501/...`, `/private/tmp/oswidget-dd*`), gồm các thư mục `dd`, `dd-main`, `dd-p02`, `dd-release`… Mình để nguyên vì bundle vẫn còn và không phải của mình. `pluginkit -m -v -i local.oswidget.app.widget` chỉ có một plug-in, của `/Applications`.

## Tự review

- Đọc toàn bộ diff `main...HEAD`. Hành vi bắn, tạm dừng, đếm và dữ liệu lưu không đổi, trừ các điểm đã nêu. Nhắc không đổi giữ nguyên bộ đếm. Lý do tạm dừng, `tick_late` và heartbeat như cũ. `reminders.json` không đổi định dạng. `store.json` thêm `reminders_enabled`. Decoder cũ bỏ qua key lạ, nên widget cũ vẫn đọc được file.
- Mỗi mục có ít nhất một đột biến làm test mới hỏng (a, b, c, d, g, như đã ghi ở trên).
- Render offscreen (harness SwiftPM ở scratch, dùng chính `RemindersSettingsView.swift`, `PopupContentView.swift`, `PopupPanel.swift`, `ThemeClock.swift` và OSWidgetKit của nhánh):
  - Bộ chọn thứ: như ở mục f.
  - Popup của hai mục cùng lượt (một mục server từ vòng sync và một nhắc nhở bắn): reader trả serial 2 với 2 mục. Popup hiện nhắc nhở mới nhất, "Nhìn ra xa **20 giây**" được in đậm và hiện một lần, kèm "+1 mục khác". Sáng và tối đều đúng.
  - Thẻ rút gọn: dòng chi tiết là "Nhìn ra xa 20 giây", không còn `**`.
- Rủi ro còn lại của g: nếu macOS gửi `com.apple.screenIsLocked` mà phiên không thật sự khoá (chưa thấy trường hợp này), sau khoảng 60 giây bộ đếm sẽ chạy lại và tính phần đó là dùng máy, tối đa tới ngưỡng nghỉ.

## Kiểm tra trên nhánh

- `heavy-run.sh -c 'cd …/OSWidgetKit && swift test'`: 497 test trong 45 suite, đều đạt (main có 479).

## Merge, build và cài

- Merge `--no-ff` vào main ở `0d8cd2d` (2026-12-03). Worktree đã gỡ, nhánh đã xoá; `git worktree list` chỉ còn bản checkout chính.
- Trên main: `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'` cho 497 test trong 45 suite, đều đạt.
- `heavy-run.sh -c '… xcodegen generate && xcodebuild … -configuration Release …'`: BUILD SUCCEEDED, không có hộp thoại keychain nào chặn.
- Cài theo `docs/setup-guide.md` lúc 07:03:03. Bản cũ (Release của 5ba89b9, pid 66402) được sao lưu ở `/var/folders/0n/9rp1_nfn2yv4stdvyz6tzx_r0000gn/T/tmp.9LmzXyMrlo/What's up.app`. `codesign --verify --deep --strict` đạt.
- Kiểm sau khi chạy, chỉ đọc log: một tiến trình `OSWidget` (pid 83263); `realtime.state joined` lúc 07:03:07.321 và `sync.status state=ok` lúc 07:03:07.878; `reminder.heartbeat paused=false reasons=none tracked=0 max_elapsed_s=0` lúc 07:07:41; không có `reminder.file_corrupt` hay `model.decode_skipped` nào từ tiến trình app.
- `reminders.json`: macOS không cho Terminal đọc nội dung file trong group container ("Operation not permitted"), nên không tính được checksum. Thay vào đó mình so metadata trước và sau khi cài: cùng `size=81`, `mtime=Dec 2 21:16:51 2026` và inode `276759478`. File không bị ghi lại, nên nhắc nhở và hai ngưỡng của operator còn nguyên.
- Dọn dẹp: đã gỡ đăng ký LaunchServices và pluginkit của bản build nháp, rồi xoá derived data. `pluginkit -m -v -i local.oswidget.app.widget` còn đúng một plug-in, của `/Applications`. Đã xoá harness render, các script tải và probe. Không còn tiến trình nào do session này chạy.
