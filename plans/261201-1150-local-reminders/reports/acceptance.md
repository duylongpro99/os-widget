# Nghiệm thu: Nhắc nhở cục bộ

Ngày 2026-12-02, giờ Asia/Saigon. Kiểm trên MacBook với `/Applications/What's up.app` build Release từ main 73358d2 (cài lúc 10:22). Bằng chứng lấy từ `log stream --predicate 'subsystem == "local.oswidget.app"'` ghi ra file ngoài repo, từ các dòng `widget.timeline` của widget (số chưa đọc và mục trên cùng), từ đọc giao diện qua accessibility và từ ảnh chụp trong thư mục scratch của session (không đưa vào repo vì có mục thật của người dùng và cấu hình).

Kết luận: AC1, AC2, AC3, AC5, AC6, AC7 và AC8 đạt. AC4 đạt một phần: nhắc theo giờ bắn đúng giờ, đúng thứ, kể cả khi màn hình khoá, và giờ bị lỡ quá cửa sổ nhắc bù thì không bắn. Riêng việc bắn bù một lần khi máy thức trong cửa sổ chưa thấy trên máy thật, vì ở lượt kiểm, máy thức sau khi cả hai giờ hẹn đã quá cửa sổ. Phần này được unit test chứng minh, và operator chấp nhận unit test cho phần này ngày 2026-12-02, không chạy thêm trên máy. Hai lỗi popup thấy trên 73358d2 đã được sửa và kiểm lại đạt trên 5ba89b9.

## Kết luận theo AC

| AC | Kết quả | Bằng chứng chính |
|---|---|---|
| AC1 | PASS | Bắn sau 1, 2, 3 phút dùng máy (10:25:51, 14:51:36, 15:54:37, 21:00:43), mỗi lần có `popup.shown` |
| AC2 | PASS | Nghỉ bằng idle hay bằng ngủ/khoá đủ ngưỡng đều đưa bộ đếm về 0, khoá ngắn hơn ngưỡng thì giữ số đếm, ngưỡng 2 phút đặt trong Cài đặt có hiệu lực không cần chạy lại app (xem bước 15:53 và lượt 21:00). Một lần bắn sau khi quay lại không quan sát trực tiếp được, vì operator rời máy ngay sau khi mở khoá, nhưng bộ đếm chạy lên từ 0 và AC1 cho thấy đủ khoảng thì bắn |
| AC3 | PASS | Mỗi nhắc nhở một dòng, lần bắn đưa dòng lên đầu và chưa đọc |
| AC4 | PASS trên máy, trừ bắn bù trong cửa sổ (unit test, operator chấp nhận 2026-12-02) | Đúng giờ đúng thứ (thức và khoá màn hình) và không bắn bù khi quá cửa sổ: PASS trên máy. Bắn bù một lần trong cửa sổ lúc thức: chưa thấy trên máy; operator chấp nhận unit test cho phần này ngày 2026-12-02: `fireMissedWhileAsleepIsCaughtUpWithinTheWindow` và `wakeCatchesUpATimeMissedWhileAsleepWithinTheWindowOnce` (`apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/ReminderSchedulerTests.swift:187`, `:224`) |
| AC5 | PASS | Yên lặng, công tắc "Nhắc nhở", công tắc `notification` (10:31–10:35) |
| AC6 | PASS | Đã đọc và xoá từ danh sách (10:36) và từ widget (17:21), không có `sync.queue_sent` cho id `local-reminder-`; các vòng poll giữ dòng; dòng đã xoá trở lại ở lần bắn sau |
| AC7 | PASS | Thoát và mở lại giữ nhắc nhở và dòng; sửa, tắt, xoá có hiệu lực ngay |
| AC8 | PASS | `swift test` 464 test trong 43 suite đạt |

## Cài đặt

- Build: `xcodegen generate` rồi `xcodebuild` Release qua `heavy-run.sh`, BUILD SUCCEEDED, không hiện hộp thoại codesign. Cài theo `docs/setup-guide.md`.
- Bản cũ sao lưu ở `/var/folders/0n/9rp1_nfn2yv4stdvyz6tzx_r0000gn/T/tmp.co76JJrX9u`.
- `codesign --verify --deep --strict` đạt; entitlement có `app-sandbox`, `network.client`, `application-groups`; `pluginkit -m -v -i local.oswidget.app.widget` liệt kê đúng một plug-in, trong `/Applications/What's up.app`.
- Token và danh sách còn nguyên: vòng sync đầu sau khi cài có `realtime.state joined`, `sync.status state=ok`, và widget vẫn báo `unread=18` như trước khi cài.
- Giới hạn: Terminal không đọc được group container (`Operation not permitted`, quyền App Data của macOS), nên không đọc trực tiếp `store.json` hay `reminders.json`. Thay vào đó dùng log `widget.timeline` (widget đọc `store.json`) và danh sách trong Cài đặt.

## Trạng thái ban đầu

Ghi lúc 10:23 trước khi đổi gì: chế độ yên lặng tắt; "Popup tự mở" bật cả `notification`, `generic`, `vocab`, "Nhắc nhở"; tab "Nhắc nhở" hiện "Chưa có nhắc nhở nào." với ngưỡng 5 và 60 phút, tức chưa có nhắc nhở nào được lưu.

## Kết quả trên bản cài từ 73358d2

| Kiểm | Kết quả | Quan sát | Giờ |
|---|---|---|---|
| AC1 | PASS | Nhắc 1 phút tạo 10:24:39, `reminder.fired kind=interval id=94ac259d…` lúc 10:25:51 (72 giây), `popup.shown id=local-reminder-94ac259d… others=0`; ảnh `shots/popup-interval-1.png` | 10:25 |
| AC3 | PASS | Mỗi nhắc nhở một dòng: `widget.timeline unread` 18→19→20 khi hai nhắc bắn lần đầu, giữ nguyên ở các lần bắn sau, `top=local-reminder-…` của lần bắn mới nhất; danh sách lúc 10:31 có đúng ba dòng nhắc nhở, chưa đọc, trên cùng (`shots/list-1031-three-rows.png`) | 10:25–10:31 |
| AC4 (thức) | PASS | Nhắc 10:30 T4 bắn `10:30:00.176 kind=daily id=b1499c89…`; nhắc 10:30 T5 không bắn. Lặp lại khi máy thức: 11:36:01, 11:39:01, 12:17:00, 12:20:00 đúng phút | 10:30 |
| AC5 | PASS | Yên lặng: `popup.suppressed reason=quiet`, dòng lên đầu (10:31:51, 10:32:51); tắt "Nhắc nhở": `reason=kind` (10:33:51); chỉ tắt `notification`: `popup.shown` (10:34:51) | 10:31–10:35 |
| AC6 (danh sách) | PASS | Đã đọc từ danh sách: unread 21→20 (10:36:20); xoá dòng "Thử nhắc 2 phút": unread 21→20 (10:36:54), lần bắn 10:38:51 đưa dòng trở lại chưa đọc; không có `sync.queue_sent` cho id `local-reminder-`; các vòng poll 10:37:21, 10:45:18, 10:50:18 giữ nguyên dòng. Không thấy `sync.reconcile` trong phiên | 10:36–10:50 |
| AC6 (widget) | Làm trên 5ba89b9 | Widget bị cửa sổ của operator che, nút widget không nhận AXPress; làm lúc 17:21 (xem dưới) | |
| AC7 | PASS | Thoát 10:40:18 và mở lại: bốn nhắc nhở và trạng thái tắt còn, unread không đổi; sửa tiêu đề/nội dung 10:41:29: danh sách hiện "Thử nhắc 2 phút (đã sửa)" ngay, popup 10:43:18 hiện tiêu đề và nội dung mới; tắt nhắc 1 phút 10:37:17: không bắn 10:37:51, 10:38:51; xoá nó 10:42:15: unread 22→21 | 10:37–10:43 |
| AC8 | PASS | `swift test` qua `heavy-run.sh`: "Test run with 464 tests in 43 suites passed"; gồm các suite "Active-use clock", "Daily schedule", "Reminder scheduler", "Local reminder items" (`fullSyncKeepsLocalRowsAndDropsServerOnes`, `readUnreadAndDeleteApplyDirectlyWithoutQueueing`) | 10:27 |
| AC2 | Làm trên 5ba89b9 | Bước operator hoãn tới bản có log pause/resume (xem dưới). Lần "không bắn lại" 12:04–14:02 không phải lỗi: nhắc a27ccb1c đã bị tắt trong Cài đặt (thao tác giao diện 12:17:09–12:17:14, không phải script kiểm), mình đọc nhầm checkbox 0 thành bật lúc 12:21:14; session debug xác nhận (`plans/reports/debug-261202-interval-reminder-stall.md`). Bật lại bằng AX lúc 14:02:01: bắn 14:04:29.899 và 14:06:29.936, idle HID tối đa 92 giây | 12:04–14:07 |
| `tick_late` khi dùng bình thường | PASS | Không có dòng nào 10:22–10:50 | |
| `tick_late` sau khi ngủ | Lỗi nhỏ | `12:16:00.765 reminder.tick_late gap_s=311`: báo nhầm vì `willSleep` tới lúc 12:10:34, 30 giây trước khi máy ngủ thật, và một tick trong khoảng đó xoá cờ tạm dừng | 12:16 |
| CPU/Energy | PASS | `top` mỗi 5 giây: có một nhắc theo thời gian dùng máy đang bật thì CPU trung bình 0,42% (trung vị 0,30, gồm một vòng sync); không có thì 0,15% (trung vị 0) | 10:47–10:51 |
| Cửa sổ Cài đặt | PASS | Cửa sổ là key, sáng và tối: công tắc và ngày đã chọn màu xanh nhấn, ở chế độ tối T4 đã chọn khác rõ các ngày khác; sheet mở trong tab; cửa sổ 460×280 ở "Kết nối", 520×396/496 ở "Nhắc nhở"; Lưu ở "Kết nối" hiện "Đã lưu." và không gây vòng sync (`shots/m-light.png`, `shots/m-dark.png`) | 10:44–10:46 |
| Hai nhắc bắn cùng tick | Lỗi trên 73358d2, đã sửa (PASS trên 5ba89b9, xem dưới) | 10:26:51 bắn 94ac259d và a27ccb1c, chỉ `popup.shown id=…a27ccb1c… others=0` | 10:26 |
| Nội dung in hai lần | Lỗi trên 73358d2, đã sửa (PASS trên 5ba89b9, xem dưới) | Popup hiện cả summary và body cùng một chữ | 10:25 |

## Kiểm lại trên bản cài từ main 5ba89b9

Cài lúc 14:11:04 theo cùng các bước: BUILD SUCCEEDED qua `heavy-run.sh`, không có hộp thoại codesign, `codesign --verify --deep --strict` đạt, `pluginkit` liệt kê đúng một plug-in trong `/Applications/What's up.app`, vòng sync đầu `sync.status state=ok`. Bản cài trước đó (73358d2) sao lưu ở `/var/folders/0n/9rp1_nfn2yv4stdvyz6tzx_r0000gn/T/tmp.Q3AtJUA4Vw`.

| Kiểm | Kết quả | Quan sát | Giờ |
|---|---|---|---|
| AC1 | PASS | Thêm "Thử chỉ tiêu đề" (2 phút) 14:49:46; `14:51:36.267 reminder.fired kind=interval id=a806728d…` (110 giây) | 14:49–14:51 |
| Hai nhắc cùng tick | PASS | a27ccb1c và a806728d bắn 14:51:36.266/.267; một `popup.shown id=local-reminder-a806728d… others=1`; popup hiện "+1 mục khác" (`shots/recheck-popup-25339.png`) | 14:51 |
| Nhắc không có nội dung | PASS | Popup chỉ có tiêu đề "Thử chỉ tiêu đề", không có dòng nội dung trống (`shots/recheck-popup-25339.png`) | 14:51 |
| Nội dung in một lần | PASS | "Nội dung đã sửa" hiện đúng một lần ở popup 14:53:36 (`shots/recheck-popup-text.png`), thẻ mở rộng trong danh sách (`shots/recheck-list.png`), cửa sổ chi tiết (`shots/recheck-detail.png`) và widget lớn (`shots/nc-18821.png`) | 14:53–14:56 |
| `reminder.changed` | PASS | 14:49:46 ×2 `enabled=true kind=interval`; 14:51:56 và 14:53:53 `enabled=false` | 14:49–14:54 |
| `reminder.settings` | PASS | Nhắc bù 60→61→60: `break_min=2 catchup_min=61` (14:56:00.906), `catchup_min=60` (14:56:01.584) | 14:56 |
| Heartbeat | PASS | Mức info `14:50:38 reminder.heartbeat paused=false reasons=none tracked=2 max_elapsed_s=62`; mức debug ở mỗi tick | 14:13–14:56 |

### Bước operator lúc 15:53 (bản 5ba89b9)

Chuẩn bị bằng accessibility lúc 15:41: ngưỡng nghỉ 2 phút, nhắc bù 2 phút, "Thử nhắc 2 phút (đã sửa)" (a27ccb1c) đổi thành 3 phút và bật lúc 15:52:00, hai nhắc theo giờ 16:06 T4 (b1499c89) và 16:09 T4 (a075103d).

| Kiểm | Kết quả | Quan sát | Giờ |
|---|---|---|---|
| AC2 (dùng máy đếm) | PASS | Heartbeat `max_elapsed_s` 30, 61, 90, 122, 150 rồi `15:54:37.548 reminder.fired kind=interval id=a27ccb1c…` (3 phút dùng máy) | 15:52–15:54 |
| AC2 (nghỉ thì tính lại) | PASS | Operator rời máy: từ 15:55:05 đến 15:57:06 heartbeat giữ `max_elapsed_s=0` (idle quá ngưỡng 2 phút ở mỗi tick nên đếm lại từ đầu), không bắn thêm | 15:55–15:57 |
| AC2 (khoá màn hình dừng đếm) | PASS | `15:57:27.563 reminder.pause reason=screenLocked idle_s=0`; heartbeat `paused=true` suốt lúc khoá; `16:07:38.065 reminder.resume … counting=true`; heartbeat sau mở khoá `max_elapsed_s=28` (đếm lại từ 0) | 15:57–16:08 |
| AC4 (nhắc theo giờ khi màn hình khoá) | PASS | `16:06:01.006 kind=daily id=b1499c89…` và `16:09:01.000 kind=daily id=a075103d…`, mỗi lần một `popup.shown` | 16:06, 16:09 |
| AC4 (máy ngủ) | Chưa đủ | Máy ngủ thật 16:21:10 (`reminder.pause reason=systemAsleep`) đến 17:16:13 (`reminder.resume reason=systemAsleep`), nhưng không có nhắc theo giờ nào đến hạn trong lúc ngủ, nên phần nhắc bù được kiểm ở lượt bổ sung | 16:21–17:16 |

### Widget (AC6)

Operator không làm bước này; session làm lúc 17:21. Các nút của widget không có action accessibility (AXPress không sinh `widget.intent`), nên dùng một cú click thật cho mỗi nút: ẩn tạm các app để widget không bị che, chụp lại vùng widget ngay trước mỗi click, đối chiếu toạ độ với khung accessibility của nút, không gõ phím, rồi hiện lại các app và trả ứng dụng phía trước như cũ.

| Kiểm | Kết quả | Quan sát | Giờ |
|---|---|---|---|
| ✓ trên dòng nhỏ | PASS | Dòng "Thử theo giờ bỏ lỡ": `17:21:11.025 widget.intent action=read id=local-reminder-a075103d…`, `widget.inbox_drained count=1`, `widget.timeline unread` 22→21; dòng chuyển sang đã đọc, mất nút ✓ | 17:21 |
| Thùng rác trên dòng nhỏ | PASS | Dòng "Thử chỉ tiêu đề": `17:21:26.153 widget.intent action=delete id=local-reminder-a806728d…`, `widget.inbox_drained count=1`, unread 21→20; dòng biến khỏi widget; danh sách trong app báo "20 chưa đọc" | 17:21 |
| Chỉ cục bộ | PASS | Không có `sync.queue_sent` nào sau hai thao tác; cả phiên không có `queue_sent` cho id `local-reminder-` | |

### Lượt bổ sung lúc 21:00 (bản 5ba89b9)

Chuẩn bị bằng accessibility: ngưỡng nghỉ 2 phút và nhắc bù 2 phút (20:50:02), C "Thử theo giờ hôm nay" lúc 21:05 T4 và D "Thử theo giờ bỏ lỡ" lúc 21:07 T4 (bật 20:50:08–20:50:09), nhắc 3 phút a27ccb1c bật lúc 20:58:01. Dự kiến operator dùng máy lúc 21:00, khoá 21:01, mở khoá 21:03, cho máy ngủ 21:04 và đánh thức lúc 21:08. Thực tế máy thức lúc 21:10:48.

| Kiểm | Kết quả | Quan sát | Giờ |
|---|---|---|---|
| Đếm trước khi khoá | PASS | Heartbeat 29, 59, 89, 118, 149 rồi `21:00:43.068 reminder.fired kind=interval id=a27ccb1c…` và `popup.shown` | 20:58–21:00 |
| Khoá ngắn hơn ngưỡng giữ số đếm | PASS | `21:01:07.310 reminder.pause reason=screenLocked idle_s=0`, `21:03:03.381 reminder.resume … counting=true`. Lần khoá chỉ dài 116 giây, ngắn hơn ngưỡng 120, nên số đếm được giữ: heartbeat 33 lúc 21:03:12 (24 giây trước khi khoá cộng 9 giây sau khi mở) rồi 63 lúc 21:03:43 | 21:01–21:03 |
| Ngủ máy dừng đếm | PASS | `21:04:09.932 reminder.pause reason=systemAsleep idle_s=0`, sau đó có thêm lý do `displayAsleep` và `screenLocked`; thức `21:10:48.620 reminder.resume reason=systemAsleep … counting=false`; mở khoá `21:10:51.574 reminder.resume reason=screenLocked reasons=none counting=true` | 21:04–21:10 |
| Nghỉ đủ ngưỡng thì đếm lại từ 0 | PASS | Trước khi ngủ số đếm khoảng 89 (63 lúc 21:03:43 cộng 26 giây), sau khi mở khoá heartbeat 22 lúc 21:11:14 rồi 51, 80, 111: đếm từ lúc quay lại. Sau đó operator rời máy (input cuối khoảng 21:10:54), và đến tick 21:13:14 idle đã khoảng 140 giây nên số đếm về 0 và giữ 0 tới 21:15:14 | 21:10–21:15 |
| Giờ bị lỡ quá cửa sổ không bắn bù | PASS | Máy thức lúc 21:10:48 với cửa sổ nhắc bù 2 phút: C trễ 5 phút 48 giây, D trễ 3 phút 48 giây; không có `reminder.fired kind=daily` nào sau khi thức | 21:10 |
| Bắn bù một lần trong cửa sổ | CHƯA THẤY | Vì máy thức trễ hơn dự kiến, D đã quá cửa sổ nên không có lần bắn bù nào để quan sát | |
| `tick_late` | PASS | Không có dòng `reminder.tick_late` nào trên 5ba89b9 (14:11–21:16), kể cả qua lần ngủ thật 16:21–17:16 và lần ngủ 21:04–21:10 | |
| Không gửi gì lên server | PASS | Không có `sync.queue_sent` nào từ 15:52 tới cuối phiên | |

Hệ thống ghi khoá màn hình, mở khoá và ngủ máy đúng các giờ trên (loginwindow `screenIsLocked` 21:01:07, `screenIsUnlocked` 21:03:03, kernel `PMRD: SleepWake` 21:04:09, `screenIsUnlocked` 21:10:51).

### Quan sát thêm

- Nhắc theo thời gian dùng máy có thể bắn sớm tới khoảng một tick (30 giây). Nhắc 3 phút bắn 165 giây sau khi bật lúc 21:00:43, nhắc 2 phút bắn sau 110 giây lúc 14:51:36. Nguyên nhân: nhắc mới bật bắt đầu từ 0 (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift:57`), nhưng tick đầu sau đó cộng cả quãng từ tick trước, gồm phần trước lúc bật (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ActiveUseClock.swift:89`, `:135-140`). Sai lệch này nhỏ so với khoảng nhắc thật (20 phút), nên không ghi là lỗi.

## Khôi phục

- 21:16: tắt rồi xoá cả bốn nhắc thử trong Cài đặt (`reminder.removed` cho a27ccb1c, b1499c89, a075103d, a806728d); tab "Nhắc nhở" hiện "Chưa có nhắc nhở nào.". Không xoá `reminders.json`.
- Ngưỡng trả về 5 và 60 (`reminder.settings break_min=5 catchup_min=60` lúc 21:16:51).
- Chế độ yên lặng vẫn tắt và cả bốn công tắc "Popup tự mở" vẫn bật như lúc đầu. Đã trả về lúc 10:35, và từ 10:36 tới cuối phiên không có `popup.suppressed` nào, trong khi cả nhắc thử lẫn mục server vẫn hiện popup.
- App vẫn chạy (một tiến trình `OSWidget`), bản cài từ 5ba89b9; cửa sổ Cài đặt để mở. Xoá nhắc nhở thì dòng của nó cũng mất khỏi danh sách và widget.

Ảnh nằm trong `/private/tmp/claude-501/-Users-onedayin20902-personal-os-widget/79b7d1e1-a415-40b7-aaca-3885daefe225/scratchpad/shots/`.

## Sự cố khi kiểm

- Lúc 10:53, hai cú click giả và phím "1136" mà mình định gửi vào bộ chọn giờ lại rơi vào Chrome của operator (cửa sổ Cài đặt không ở trước). Từ đó chỉ dùng thao tác accessibility.
- Lúc 11:20, bước tự động bật nhắc 2 phút thất bại vì màn hình tắt (11:15:52–11:20:38). Lúc 12:16, script coi lần mở khoá sau 10 phút là phút 2:15 của bước operator, nên đặt nhắc bù về 0; đã trả về 60 lúc 12:18.
- Hai báo động nhầm, cả hai đã rút lại:
  1. Lúc 12:21, mình báo "nhắc mỗi N phút dùng máy ngừng bắn sau khoá màn hình và ngủ máy". Thật ra mình đọc sai kết quả accessibility: checkbox dòng 1 trả về 0 mà mình đọc thành "đang bật". Nhắc a27ccb1c đã bị tắt trong Cài đặt (thao tác giao diện 12:17:09–12:17:14, bắt đầu từ một lần bấm status item mà không script kiểm nào làm).
  2. Các lần kiểm sau đó, lúc 13:26 (khoá không ngủ) và 13:43–13:47 (ngưỡng nghỉ 60), cũng được báo là "vẫn không bắn" như bằng chứng cho lỗi trên. Khi đó nhắc vẫn đang tắt, nên các lần này không chứng minh gì.

  Session debug xác nhận không có lỗi trong đường đếm (`plans/reports/debug-261202-interval-reminder-stall.md`). Bật lại lúc 14:02:01 thì nhắc bắn đều. Từ đó mọi giá trị checkbox được đọc và ghi dưới dạng số. Chẩn đoán này dẫn tới việc thêm log thay đổi, tạm dừng, chạy lại và heartbeat trong 5ba89b9.
- Lúc 15:51, câu hướng dẫn widget gửi operator giả định thẻ trên cùng có nút đánh dấu đã đọc, nhưng thẻ trên cùng lúc đó đã đọc nên không có nút này. Operator bấm ✓ trên hai mục server thật (05928498…, 63727e17…), và hai mục được đánh dấu đã đọc trên server (`sync.queue_sent … status=204`). Không hoàn tác vì không được sửa mục server; bước widget sau đó chỉ chạm các dòng nhắc thử.
