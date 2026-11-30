# Cài lại MacBook và kiểm báo lỗi, circuit breaker, "+N"

Ngày 2026-11-30 (Asia/Saigon), MacBook, session `m5-p06-install`. Operator nhìn và thao tác tay, câu trả lời relay qua supervisor `supervisor-project`; lời operator dưới đây là nguyên văn.

## Kết luận

Bản `main` tại `f443b5e` (có Phase 1, 2 và 7) đã cài vào `/Applications/OSWidget.app` lúc 10:35:54 và là bản dùng hằng ngày. Yêu cầu 1, 2, 3, 4, 6 và 7 đạt trên app thật. Yêu cầu 5 (ngoại tuyến) không chạy trên máy thật: operator chấp nhận mà không cần kiểm. Trạng thái cuối: token và URL thật đã về, `scripts/acceptance-menu-bar.sh 1` PASS, `GET /items` không còn mục thử nào của phase này.

| # | Yêu cầu | Kết quả |
|---|---|---|
| 1 | Cài từ `main`, một widget đăng ký | Đạt |
| 2 | `acceptance-menu-bar.sh 1`, `acceptance-widget.sh 2` | Đạt (`latency_ms=605`; widget chậm nhất 375 ms) |
| 3 | Token sai | Đạt |
| 4 | Server không phản hồi | Đạt |
| 5 | Ngoại tuyến | Không chạy trên máy thật; operator chấp nhận |
| 6 | "+N" | Đạt (xoá qua API thay vì trong danh sách, xem mục 6) |
| 7 | Circuit breaker | Đạt |

## 1. Cài đặt

- Mã: `git archive f443b5e apps/macos` vào scratchpad ngoài repo, `xcodegen generate`, `xcodebuild -scheme OSWidget -configuration Release -allowProvisioningUpdates` với derived data trong scratchpad. `BUILD SUCCEEDED`. Số identity Apple Development trước và sau build: 1 và 1, không chứng chỉ nào được tạo.
- Thoát bản cũ (PID 85275, cài 2026-11-27 21:53) bằng `osascript -e 'quit app "OSWidget"'`, xoá `/Applications/OSWidget.app`, `ditto` bản mới vào, `open`. Tiến trình mới PID 63177, lstart 2026-11-30 10:35:53; giờ cài 10:35:54.
- `codesign --verify --deep --strict`: đạt. `codesign -dv`: `Identifier=local.oswidget.app`, `TeamIdentifier=22LZWPB3XL`, `flags=0x10000(runtime)`, ký 2026-11-30 10:35:40.
- Entitlements: app có `app-sandbox`, `application-groups` `22LZWPB3XL.os-widget`, `network.client`; `OSWidgetWidget.appex` có `app-sandbox` và App Group, không có `network.client`.
- `pluginkit -m -v -i local.oswidget.app.widget`: một plug-in, `/Applications/OSWidget.app/Contents/PlugIns/OSWidgetWidget.appex`. Derived data đã xoá ngay sau khi cài; kiểm lại vẫn một plug-in.
- Log sau khi mở: `10:35:55.547 realtime.state joined`, `10:35:56.091 sync.applied seq=733..752 new=0`, `10:35:56.092 sync.status state=ok`.

## 2. Không hồi quy

Token lấy từ Keychain trong môi trường của lệnh, không in ra. `acceptance-menu-bar.sh` đọc câu trả lời từ `/dev/tty`, nên chạy qua một wrapper pty ngoài repo; `acceptance-widget.sh` đọc từ FIFO (`OPERATOR_INPUT`). Câu trả lời "y" là câu operator trả lời.

- `scripts/acceptance-menu-bar.sh 1` (run `m2-20261130T103658-64728`): `popup.shown id=73c55e92-… others=0 latency_ms=605`, `PASS 1 popup shown … latency_ms=605 (<= 5000)`.
- `scripts/acceptance-widget.sh 2` (run `m3-20261130T103713-65324`): chậm nhất mỗi vòng 150, 181, 375, 314, 279 ms từ `sync.applied` tới `widget.timeline`; `PASS 2 top in under 5 s in 5 rounds`.
- Operator (10:40): "1. y 2. y" (thấy popup; "top 5" ở đầu cả hai widget và đầu danh sách).
- Cả hai script tự xoá mục của mình (`DELETE … -> 204`).

## 3. Token sai

Operator đổi token client trong "Cài đặt…" sang một chuỗi sai và tự giữ token thật (không qua session).

```text
11:01:53.072 sync.start
11:01:53.182 sync.circuit state=auth_blocked failures=0 cooldown_s=1800
11:01:53.182 sync.auth_failed
11:01:53.183 sync.status state=auth_failed
```

Operator (11:04): "1. 11:00 / 2. icon tam giác, Dòng đầu là token sai (lỗi 401), có 'Mở cài đặt' / 3.vẫn hiện icon tam giác".

Ý 3 không phải lỗi app. Lần lưu lúc 11:03:06 làm circuit đóng và chạy một vòng ngay (`11:03:06.717 sync.circuit state=closed`, `sync.start`), nhưng server lại trả 401 (`11:03:06.816 sync.circuit state=auth_blocked`, `sync.auth_failed`). So sánh trong lệnh, không in giá trị: token app lưu lúc đó dài 53 ký tự, khác token client thật (64 ký tự); `GET /items` với token đó trả 401, với token thật trả 200. Operator dán lại token đủ:

```text
11:07:29.161 sync.circuit state=closed failures=0 cooldown_s=0
11:07:29.732 sync.applied seq=746..765 new=0
11:07:29.733 sync.status state=ok
```

Operator (~11:09): "icon đã về bình thường". Như vậy đổi cấu hình xoá trạng thái dừng do 401 đúng thiết kế.

## 4. Server không phản hồi

Operator đổi URL Worker sang `https://os-widget-down.invalid` khi máy có mạng (lưu lúc 11:08:49 theo log):

```text
11:08:49.971 sync.retry in=2s reason=network
11:08:52.115 sync.retry in=4s reason=network
11:08:56.393 sync.retry in=8s reason=network
11:09:04.915 sync.retry in=16s reason=network
11:09:21.981 sync.circuit state=open failures=5 cooldown_s=27
11:09:21.981 sync.status state=server_unreachable
```

Cảnh báo hiện sau 32 giây chứ không đợi 2 phút, vì thiết kế đã chốt coi "circuit đang mở" là `serverUnreachable` (plan, "Thiết kế đã chốt"). Operator (11:27): "đổi url thì icon có thành tam giác, dòng đầu tiên là 'máy chủ không phản hồi đồng bộ lần cuối 11:07 thử lại lúc 11:36', menu có item thử lại ngay". "11:07" là vòng thành công cuối ở mục 3; "11:36" khớp lần mở lúc 11:22:46 cộng 836 s (11:36:42). Đặt lại URL thật:

```text
11:27:56.127 sync.circuit state=closed failures=0 cooldown_s=0
11:27:56.957 sync.applied seq=746..765 new=0
11:27:56.961 sync.status state=ok
```

Operator (~11:29): "mọi thứ đều đạt".

## 5. Ngoại tuyến

**Không chạy trên máy thật; operator chấp nhận.** Operator (2026-11-30 11:33), trả lời lô yêu cầu 5: "approce yêu cầu này luôn nhé". Wi-Fi không bị tắt, không có dòng log cho yêu cầu này.

Phần thay thế là test của Phase 1 và 7 (`swift test`, đã pass ở review):

- `SyncStatusTests.noNetworkIsOfflineAtOnceAndRestartsTheFailingStretch`: không có mạng thì `offline` ngay, không báo server; test này hỏng khi đột biến ([p01-review.md](p01-review.md), "Kiểm đột biến").
- `SyncStatusTests.networkErrorsForAMinuteThenSuccessNeverReportTheServer`.
- `CircuitBreakerTests.failuresWithoutANetworkPathAreNotCounted` và `SyncEngineTests.failuresWithoutANetworkPathNeverOpenTheCircuit`: mất mạng không mở circuit ([p07-review.md](p07-review.md)).
- `SyncEngineTests.offlineThenOnlineBringsEveryMissedItemOnce`.

Icon không đổi khi `offline` là đọc mã ở p01-review ("`offline` không đổi icon"). Câu chữ "Ngoại tuyến · đồng bộ lần cuối HH:MM" (`SyncStatus.message`) chưa được nhìn trên máy thật.

## 6. "+N"

Lệch so với spec: mở danh sách mục thì popup tự đóng (`App/Popup/PopupController.swift:43`, `popup.closed reason=list`), nên không thể "xoá một mục trong danh sách khi popup còn mở". Mục thứ hai được xoá qua API bằng id, giống trường hợp "xoá ở máy kia" của Phase 2 yêu cầu 3. Supervisor chấp nhận (quyết định kỹ thuật, 11:36). Operator giữ chuột trong popup để dừng đếm 30 giây. Mục thử có `source` `acceptance-m5`, `ttl` 3600, run `p06-20261130T113743`.

```text
11:37:45.123 popup.shown id=ddfa5e4b-… others=0 latency_ms=1146
11:37:46.585 popup.shown id=04b847b4-… others=1 latency_ms=576
11:37:47.563 popup.shown id=0ab97d5d-… others=2 latency_ms=476
11:38:02     DELETE /items/04b847b4-… -> 204   (mục "plus 2")
11:38:03.357 sync.applied seq=749..769 new=0
11:38:18     POST lại "plus 1" cùng dedupe_key -> cùng id ddfa5e4b-…, không có vòng sync nào
11:38:24.151 popup.closed reason=button
```

Operator (~11:38): "1. +2 2. +1 3. +1". Ba mục đã xoá bằng id (204).

## 7. Circuit breaker

Cùng lần URL sai của mục 4, giữ thêm hơn 10 phút (supervisor quyết, 11:13, vì phase ghi "giữ URL sai của yêu cầu 4").

| Mở lúc | `failures` | Nghỉ thực (s) | Danh định D45 (s) | Khoảng ±20% (s) |
|---|---|---|---|---|
| 11:09:21 | 5 | 27 | 30 | 24–36 |
| 11:09:49 | 6 | 67 | 60 | 48–72 |
| 11:10:58 | 7 | 115 | 120 | 96–144 |
| 11:12:55 | 8 | 193 | 240 | 192–288 |
| 11:16:10 | 9 | 394 | 480 | 384–576 |
| 11:22:46 | 10 | 836 | 900 (trần 15 phút) | 720–1080 |

Mỗi lần hết nghỉ có đúng một `sync.circuit state=half_open`, một `sync.start` và lần mở tiếp theo. Mỗi vòng với URL sai hỏng ở request đầu, nên số request bằng số `sync.start`. Số request mỗi phút: 11:08 là 3, 11:09 là 3, sau đó 1 trong các phút 11:10, 11:12, 11:16, 11:22, và 0 ở các phút còn lại. Giới hạn là 10 mỗi phút: đạt. Menu ghi giờ thử lại (lời operator ở mục 4). Đặt lại URL thì `state=closed` (11:27:56).

"Thử lại ngay": trong lần đầu, log không có vòng nào do nút (không có `half_open` ngoài giờ hết nghỉ từ 11:22:46 tới 11:27:56), nên làm lại riêng sau mục 6:

```text
11:40:12.369 sync.start            (lưu URL sai)
11:40:32.535 sync.circuit state=open failures=5 cooldown_s=35
11:40:32.535 sync.status state=server_unreachable
11:40:50.313 sync.circuit state=half_open failures=5 cooldown_s=0   (bấm, trước khi hết nghỉ lúc 11:41:07)
11:40:50.313 sync.start
11:40:50.322 sync.circuit state=open failures=6 cooldown_s=59
11:41:45.865 sync.circuit state=closed failures=0 cooldown_s=0      (đặt lại URL)
11:41:46.694 sync.status state=ok
```

Một lần bấm chạy đúng một vòng. Operator (~11:42): "1: 11:40, 3: Thử lại lúc 11:41 4.bình thường"; "11:41" khớp 11:40:50 + 59 s.

## Trạng thái cuối

- Token và URL thật đã về: `sync.status state=ok` lúc 11:41:46.
- `scripts/acceptance-menu-bar.sh 1` lần cuối (run `m2-20261130T114202-18144`): `popup.shown id=2143ba10-… others=1 latency_ms=765`, `PASS 1 … latency_ms=765 (<= 5000)`. Operator (~11:44): "có". Script tự xoá mục của mình (`DELETE … -> 204`). `others=1` là một mục thật tới lúc đang làm (`sync.applied … new=1` lúc 11:41:46).
- `GET /items` lúc 11:42:58: 35 mục, 0 mục có `source` `acceptance-*`, không còn id nào của phase này. Mục thật của Hermes, blog và từ vựng không bị đụng tới.
- Không còn tiến trình `xcodebuild` hay `log stream` của session.

## Quan sát

Cửa sổ Cài đặt. Operator (~11:09): "khi mở cài đặt, panel không nổi lên trên cùng, và sau khi lưu, nó không tự tắt".

- Không nổi lên trên cùng: lệch so với ý định của mã, không trái yêu cầu nào trong PRD hay architecture. `App/Settings/SettingsWindow.swift` ghi rằng cửa sổ kích hoạt app, và `show()` gọi `NSApp.activate()` rồi `makeKeyAndOrderFront(nil)`. Giả thuyết chưa kiểm: với app `UIElement` trên macOS 14 trở lên, kích hoạt hợp tác có thể bị hệ thống từ chối khi app khác đang ở trước. Đề xuất sửa nhỏ ở Phase 11 hoặc một bản sửa riêng.
- Không tự đóng sau khi Lưu: đúng thiết kế (`save()` ghi "Đã lưu." và giữ cửa sổ mở); chỉ đổi nếu operator muốn.

## Bảo mật

Không token, khoá hay giá trị Keychain nào được in ra hay ghi vào báo cáo. Token chỉ được đọc vào biến hoặc file header quyền 600 ngay trong lệnh dùng nó. Tên chứng chỉ ký (có email Apple ID) cố ý không ghi.

## Câu hỏi chưa giải quyết

- Có sửa việc cửa sổ Cài đặt không nổi lên trên cùng không, và ở phase nào?
