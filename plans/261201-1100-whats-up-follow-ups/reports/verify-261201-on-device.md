# Xác minh trên MacBook: What's up follow-ups (phase 7)

Ngày 2026-12-01, 12:21–13:35, session `whats-up-follow-ups-p07-verify`. Build từ main `57c1bfb`.

## Kết quả

Mọi tiêu chí thành công của plan đều đạt trên bản Release cuối cùng. Mọi thay đổi tạm thời đã được trả lại như lúc đầu. Có một điểm cần lưu ý, không làm hỏng tiêu chí nào: ở kiểu widget đơn sắc trên nền sáng, chữ "Đã đọc" đọc được nhưng là phần tử có độ tương phản thấp nhất (xem mục "Lưu ý").

## Cài đặt

- `swift test` trên main: 377 test trong 36 suite, 0 lỗi. Các suite `Peek geometry`, `AuroraInkTests`, `PeekMoodTests`, `CountdownBarMotion` và `LoginItemMigrationTests` đều đạt.
- Khối cài trong `docs/setup-guide.md` mục 1 được chạy nguyên văn (trích ra file rồi chạy bằng `bash -e`). Bước `codesign` của extension chờ từ khoảng 12:22 đến 13:04 vì màn hình MacBook đang khoá: hộp thoại Keychain không hiện được (ảnh `01-screen-locked-1231.png`). Sau khi máy được mở khoá, build chạy tiếp: BUILD SUCCEEDED, cài lúc 13:04:09, bản cũ được sao lưu bằng `ditto` sang một thư mục tạm.
- Khối kiểm của setup guide: `codesign --verify --deep --strict` đạt; có các entitlement `app-sandbox`, `network.client` và `application-groups`; `Info.plist` có `CFBundleIdentifier` `local.oswidget.app` và `CFBundleExecutable` `OSWidget`; appex có bundle id `local.oswidget.app.widget`.

## Tiêu chí thành công

| Tiêu chí | Kết quả | Bằng chứng |
|---|---|---|
| `swift test` 0 lỗi, hơn 351 test | PASS: 377 test | `swift-test.txt` |
| Sản phẩm Release `What's up.app`, đúng bundle id, executable và appex | PASS | `install.txt`, `02-verify-block.txt` |
| `/Applications/What's up.app` có, `/Applications/OSWidget.app` không có | PASS | `02-verify-block.txt`, `39-final-state.txt` |
| `pluginkit` in đúng một dòng, dưới `/Applications/What's up.app/` | PASS | `02-verify-block.txt` |
| `sfltool dumpbtm` có đúng một bản ghi `local.oswidget.app` với đường dẫn mới; Login Items (đọc qua AX) hiện "What's up" và không có "OSWidget" | PASS. Trường `Name` của bản ghi vẫn là "OSWidget", như plan đã chấp nhận. "What's up" có ở cả "Open at Login" và "Allow in the Background". | `03b-dumpbtm.txt`, `04-login-items-ax.txt` |
| Sync mà không hỏi cấu hình: có `sync.applied` trong 60 s, không có `not_configured` | PASS. Dòng log đầu của app lúc 13:04:14.9, `sync.applied` lúc 13:04:15.7, `sync.status state=ok`, không có dòng `not_configured` nào. | `03c-log.txt` |
| `preflight` và `large-draw` exit 0; `bash -n` đạt cho cả hai script | PASS. `large-draw` cho 1 cửa sổ, 1 chữ "What's up", 16 nút có độ rộng. | `02-verify-block.txt`, `13-large-draw.txt` |
| `PeekGeometryTests` (cung offline cách vòng badge) | PASS (test). Trạng thái offline chỉ kiểm bằng render, theo quyết định của supervisor. | `swift-test.txt` |
| `AuroraInkTests`, cộng kiểm trên desktop ở kiểu đơn sắc | PASS. Ở cả nền tối và nền sáng, "Đã đọc" là một viên thuốc đặc có chữ khoét, khác hẳn "Xem chi tiết" (viên mờ, chữ sáng); dấu ✓ là hình tròn đặc có dấu khoét. Xem mục "Lưu ý" về độ tương phản trên nền sáng. | `09-widgets-monochrome-dark.png`, `10-widgets-monochrome-light.png`, `11-mono-large-controls-*.png`, `12-mono-contrast.txt` |
| `PeekMoodTests`, cộng dáng Peek của widget vocab trên desktop | PASS. Từ chưa đọc: mắt cong vui. Từ đã đọc trong khi 20 mục khác chưa đọc: dáng nghỉ, mắt tròn. Widget items vẫn mặt vui vì còn mục chưa đọc. | `07-vocab-read-others-unread-dark.png`, `08-vocab-peek-unread-vs-read.png` |
| `CountdownBarMotionTests` đạt; CPU trung bình của `OSWidget` ở giây 5–30 không quá nửa mốc | PASS. Trung bình 2,47 %, mốc là 12,49 %, giới hạn là 6,25 %. | `cpu-run{1,2,3}-top.txt`, `cpu-run{1,2,3}-script.txt` |
| `acceptance-menu-bar.sh 6` hỏi về "serendipity" và dòng tóm tắt, và đạt | PASS. Popup hiện từ, IPA, loại từ và nghĩa mà không lỗi; thẻ mở rộng trong danh sách hiện "serendipity" và "summary line must show". Session tự kiểm qua AX rồi trả lời `y`. | `36-criterion6-script.txt`, `37-criterion6-ax.txt`, `38-criterion6-expanded-card.png` |
| Báo cáo ghi PASS cho từng kiểm tra trên máy và mọi thay đổi tạm đã trả lại | PASS | mục "Khôi phục", `39-final-state.txt` |

## Các kiểm tra trên desktop của phase

- **Widget trên desktop.** Đã thêm bằng cú bấm thật qua "Edit Widgets…": "What's up" cỡ nhỏ, "Từ của giờ này" cỡ nhỏ và cỡ vừa. Cả năm widget (cộng widget vừa và lớn sẵn có) vẽ đúng ở nền tối và nền sáng (`05-widgets-dark.png`, `06-widgets-light.png`). Các widget có sẵn vẫn vẽ sau lần cài lại, không cần gỡ ra thêm lại.
- **Peek chớp mắt khi rảnh.** Lúc đầu có 21 mục chưa đọc; tôi đánh dấu đã đọc cả 21 (vào khoảng 13:12:45 thì không còn mục chưa đọc). Loạt ảnh tĩnh 3 phút (khoảng 3,5 hình/giây, `14-idle-frames/`) không bắt được cái chớp nào, vì một lần chớp chỉ dài 0,3 s và mắt nhắm khoảng 0,1 s, ngắn hơn khoảng cách giữa hai ảnh. Video sau đó (`16-idle-blink.mov`) bắt được một cái chớp ở giây 58,35, tức 13:17:36, hơn 58 giây sau khi bắt đầu quay: thấy rõ mở, nhắm, mở (`20-blink-open-closed-open.png`). Lịch chớp lặp lại sau 120–180 s, nên cái chớp trước rơi vào khoảng ảnh tĩnh đã bỏ lỡ. PASS.
- **Reduce Motion.** Bật qua System Settings bằng AX (NSWorkspace báo `true`). Bật rồi tắt chế độ yên lặng từ menu của icon. Trong video, icon nhảy thẳng từ dáng nghỉ sang dáng chìm của chế độ yên lặng và ngược lại, không có hình chuyển tiếp nào (`24-reduce-motion-frames.png`, `28-reduce-motion-off-frames.png`). Đã tắt lại; NSWorkspace báo `false` và `reduceMotion` là 0. PASS.
- **Thanh đếm ngược.** Popup nằm ở (913,36) trên màn hình tích hợp. Trong video 24 s (`31-countdown-hover.mov`, `33-bar-length-4fps.txt`), thanh ngắn lại đều khoảng 11 pt mỗi giây. Nó đứng yên ở 244 pt trong 4 s con trỏ nằm trong popup (13:29:31–35), rồi chạy tiếp từ 244 pt với cùng tốc độ. Lấy mẫu 60 hình/giây trong 10 s, thanh đổi vị trí 114 lần và mỗi lần dịch đúng 1 pt, không có cú nhảy nào (`35-bar-smoothness.txt`). PASS.

## CPU khi popup hiện (giây 5–30 sau `popup.shown`, `top -s 1`, bản Release)

| Lần | `popup.shown` | Số mẫu | OSWidget % | WindowServer % |
|---|---|---|---|---|
| 1 | 13:24:51.565 | 22 | 2,63 | 8,58 |
| 2 | 13:26:14.187 | 23 | 2,42 | 9,67 |
| 3 | 13:27:21.612 | 22 | 2,35 | 9,09 |
| Trung bình | | | 2,47 | 9,11 |
| Mốc phase 5 | | | 12,49 | 32,93 |

Quy trình theo phase 5: `scripts/acceptance-menu-bar.sh 1`, câu hỏi được trả lời sau 36 s. Mức của OSWidget bằng khoảng 1/5 mốc. WindowServer không tăng mà còn thấp hơn mốc; nó vốn nhiễu, và lúc đo máy đang chạy nặng (load average khoảng 72), nên đây không phải một phép so sánh chặt.

## Khôi phục

- Ba widget thêm vào đã gỡ. Lúc gỡ, một cú bấm lạc vào gallery đã thêm widget Weather (Forecast, cỡ vừa); tôi đã gỡ nó ngay. Desktop còn đúng widget vừa và lớn của "What's up" như lúc đầu.
- "Dim widgets on desktop" (tên trên macOS này của mục kiểu widget) đã đặt "Always" để xem kiểu đơn sắc, rồi trả về "Automatically" ngay sau khi chụp. Giao diện đã đổi sang sáng hai lần để chụp, mỗi lần đều trả về tối ngay. Reduce Motion đã bật rồi tắt ngay sau khi kiểm.
- Chế độ yên lặng tắt, như lúc đầu; nhãn icon là "có mục chưa đọc".
- Trạng thái đọc: từ vocab được đánh dấu đã đọc rồi chưa đọc lại; 21 mục được đánh dấu đã đọc rồi chưa đọc lại. Cuối cùng có 21 mục chưa đọc, đúng tập id như lúc đầu (không thiếu, không thừa).
- Item thử: các script tự xoá item của chúng (`DELETE … -> 204`); server không còn item nào có source `acceptance-*`.
- Các app tôi ẩn để chụp desktop đã được hiện lại.
- Một tiến trình `OSWidget` và một `OSWidgetWidget`. `caffeinate` và các bộ ghi của tôi đã dừng. Ba tiến trình `caffeinate -i -t 300` còn lại là do chính các tiến trình Claude Code tự chạy (của session này và của hai session khác), không phải do tôi khởi động.
- Bằng chứng nằm ngoài repo, trong scratchpad của session (thư mục `p07/`), và không được commit.

## Lưu ý

1. **Kiểu đơn sắc trên nền sáng.** "Đã đọc" và "Xem chi tiết" vẫn phân biệt được và dấu ✓ rõ. Nhưng chữ "Đã đọc" có độ tương phản 1,91:1 so với nền viên thuốc, trong khi tiêu đề hàng là 2,36:1 và "Xem chi tiết" là 2,33:1. Trên nền tối, các số này là 3,68:1, 5,53:1 và 5,04:1. Đọc được bằng mắt, nhưng đây là phần tử mờ nhất khi để widget sáng và mờ. Nếu cần sửa thì đó là một thay đổi thiết kế riêng.
2. Màn hình bị khoá làm build chậm khoảng 40 phút. Lúc màn hình khoá thì không có hộp thoại Keychain nào hiện được.

## Câu hỏi còn mở

Không có.
