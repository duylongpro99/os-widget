# Tự kiểm nghiệm thu trên MacBook: What's up redesign

Kết luận: bản Release dựng từ main `040a1ef` đã cài, giữ nguyên token và dữ liệu. Phần lớn checklist đạt khi tự kiểm bằng script, AX, ảnh chụp và cú bấm chuột thật. Còn một lỗi chặn: **widget items cỡ lớn trên desktop vẽ ra trống** (chỉ có màu nền) dù timeline vẫn tạo đúng, nên mọi tiêu chí cần widget lớn đều FAIL. Ngoài ra Login Items vẫn hiện "OSWidget".

Lượt tự kiểm chạy từ 2026-11-30 21:37 tới 2026-12-01 09:40. Giữa chừng máy ngủ khoảng 00:18–09:10 nên có một lần chạy lại.

## Bản dựng và cài đặt

- `swift test` trên main `040a1ef`: 351 test, 31 suite đều qua. `git status` không có thay đổi nào trong file đã theo dõi lúc bắt đầu.
- Cài đúng theo `docs/setup-guide.md` mục 1: `xcodegen generate`, `xcodebuild` Release với derived data tạm, thoát app, `rm -rf` rồi `ditto`, `pkill -x OSWidgetWidget`, mở app, xoá derived data.
- Sau khi cài:
  - `CFBundleName` và `CFBundleDisplayName` của app và của extension đều là "What's up".
  - `codesign --verify` đạt. Entitlement có `app-sandbox`, `network.client`, `application-groups`.
  - `pluginkit` liệt kê đúng một plug-in.
  - `scripts/acceptance-widget.sh preflight` PASS (inode 265265586).
- App đồng bộ ngay mà không hỏi token: log có `realtime.state joined` và `sync.applied seq=830..849` lúc 21:39:15.
- Bản sao lưu trước redesign từ lượt trước vẫn được giữ nguyên.

## Script nghiệm thu

| Script / tiêu chí | Kết quả | Ghi chú |
|---|---|---|
| `acceptance-menu-bar.sh 1` | PASS | latency_ms=1038. Đã thấy popup đúng tiêu đề trong ảnh chụp. |
| `acceptance-menu-bar.sh 3` (3a, 3b) | PASS | 3a: PATCH seq 856, mục chuyển "Đã đọc", số chưa đọc 19 → 18. 3b: bấm "Đánh dấu đã đọc" qua AX, server có read_at và item.read seq 858. |
| `acceptance-menu-bar.sh focus` | PASS | TextEdit ở trên trước và sau `popup.shown`. Đủ 30/30 token gõ tự động vào TextEdit. |
| `acceptance-menu-bar.sh 6` | FAIL (tiêu chí đã cũ) | Vocab giờ có view riêng: thẻ hiện từ ("serendipity") và summary, không hiện tiêu đề. Không phải lỗi app; lời nhắc của script cần cập nhật. |
| `acceptance-menu-bar.sh 4` | Không chạy | Cần tắt Wi-Fi và một máy khác, nằm ngoài phạm vi được phép. |
| `acceptance-widget.sh 2` | FAIL vì widget lớn | Phần thời gian đạt cả 5 vòng (xấu nhất mỗi vòng 707, 2243, 2296, 672, 2735 ms). Widget medium và danh sách có mục ở đầu, nhưng widget lớn trống. Lần chạy lúc 00:18 FAIL do máy đang ngủ, không tính. |
| `acceptance-widget.sh read` | FAIL vì widget lớn | Bấm chuột thật lên pill "Đã đọc" của widget medium: `widget.intent action=read` → inbox_drained sau 219 ms → server item.read seq 888. Medium và danh sách hiện đã đọc. |
| `acceptance-widget.sh delete` | PASS | Bấm thùng rác ở widget medium: item.deleted seq 892, mục biến mất khỏi widget và danh sách. |
| `acceptance-widget.sh reload` | PASS | 2 lần reload cho 5 mục (cách nhau 5257 ms), timeline cuối đúng mục cuối. Vòng sync không đổi gì thì không reload. |
| `acceptance-widget.sh checklist` | Không chạy | Các bước dựa vào hàng và ✓ của widget lớn, mà widget này đang trống. Phần chạm khi app đã thoát được kiểm tay trên widget medium (xem bảng dưới). |

Mọi mục thử (nguồn `acceptance-m2`, `acceptance-m3`, `acceptance-selfcheck`) đã xoá; cuối lượt `GET /items` còn 0 mục nguồn `acceptance-*`.

## Checklist

Bằng chứng nằm trong thư mục scratch của phiên, ngoài repo và không commit: `/private/tmp/claude-501/-Users-onedayin20902-personal-os-widget/ee6990eb-38c2-44aa-a931-f9765c3780ab/scratchpad/evidence/`.

| Mục | Kết quả | Bằng chứng |
|---|---|---|
| Tên "What's up" trong app, popup, danh sách, widget | PASS | Info.plist, `c03.png`, `c04s.png`, `c19.png` |
| Tên trong Login Items | FAIL | System Settings (AX) hiện "OSWidget" ở cả Open at Login lẫn Allow in Background (`43-login-items.png`); tên lấy từ file `OSWidget.app` |
| Icon unread lúc nghỉ, có chấm | PASS | `c01-icon-big.png` |
| Icon new: animation khi có mục | PASS ở lượt trước; lượt này thấy ảnh popup | `c04s.png` |
| Icon quiet lúc nghỉ và animation ("z", chìm xuống) | PASS | `strip-motion-quiet-on.png` |
| Từ quiet về unread: nhô lên, chấm nở ra | PASS | `strip-motion-quiet-off.png` |
| Icon idle, offline, attention | Chỉ render | `render/menubar-contact-sheet.png`; idle cần 0 mục chưa đọc, nên không đánh dấu đọc dữ liệu thật |
| Reduce Motion: không có khung animation | PASS | Bật qua System Settings (AX), `NSWorkspace` báo true; `strip-rm-quiet-on.png`, `strip-rm-quiet-off.png` nhảy thẳng sang tư thế mới; đã trả về tắt |
| Sáng và tối: popup, danh sách, cửa sổ lớn, widget | PASS, trừ widget lớn | `c-23/24/25/26*`, `c29.png`, `c32.png`, `c-23-widgets-light.png` (popup sáng) |
| Bảng màu theo `PaletteSchedule` | PASS (so bằng mắt) | 21:39 matcha (dải xanh lá, `c03.png`); 09:2x mist (xanh ngọc → oải hương, `c-24-list-light.png`, `c32.png`); `render/palette-now.txt` |
| Danh sách: mục mới nhất mở rộng, chip cùng một hàng | PASS | `c03.png`, `c28.png` |
| Mục dài bị cắt kèm "Xem tiếp trong cửa sổ lớn" | PASS | `c28.png` |
| Đánh dấu đọc / chưa đọc cập nhật số và widget | PASS | 21 → 20 → 21; `c34.png` |
| Cửa sổ lớn mở từ "Xem tiếp", ⤢ và nhấp đúp | PASS | AX và cú nhấp đúp thật; `c29.png` |
| Trước/sau và ↑/↓ | PASS | B ↔ A theo cả nút "Tin trước"/"Tin sau" lẫn phím |
| Esc đóng cửa sổ | PASS | Số cửa sổ về 0 |
| Nhớ khung sau khi khởi động lại; căn giữa lần mở | PASS | Lần mở đầu ở (306,103), cỡ 900×672: giữa theo chiều ngang. Dời sang (200,150), thoát app, mở lại thì về đúng (200,150). Đã trả về (306,103). Không xoá key autosave. |
| Xoá mục đang hiện thì chuyển sang mục bên cạnh | PASS | B → A (`c31.png`) |
| Widget medium, sáng/tối, đầy đủ màu và mờ | PASS | `c14.png` (mờ), `c19.png`, `c-25-widgets-dark-full.png` |
| Widget items lớn | **FAIL** | Trống: trắng ở chế độ sáng, đen ở chế độ tối (`c15.png`, `c20.png`, `c34.png`), dù `widget.timeline family=large` vẫn có và đã `pkill` extension rồi nạp lại |
| Widget items nhỏ, vocab nhỏ và vừa | Chỉ render | Không có trên desktop; `render/widget-*` |
| Pill "Đã đọc" và ✓, chế độ accented | Chỉ render | Pill hiện nhưng cùng kiểu với "Xem chi tiết"; ✓ mờ (`render/`) |
| Chạm "Xem chi tiết" trên widget mở danh sách tại mục đó | PASS | Cú bấm thật, `list.shown active=true`, `c40.png` |
| Chạm pill khi app đã thoát | PASS | Widget cập nhật ngay; server chưa có read_at; mở app thì read_at = 02:38:56Z |
| Deep link `whatsup://item/<id>` | PASS | Danh sách mở, mục cũ được mở rộng, có viền nổi bật và đánh dấu đã đọc (`c35.png`) |
| Chạm hàng hoặc ✓ của widget lớn | Chặn bởi lỗi widget lớn | |
| CPU khi popup hiện | PASS có ghi chú | 4–12% trong lúc thanh đếm ngược chạy; 1–2% sau khi đóng |
| CPU về nghỉ trong 2 s sau animation | Chưa kết luận | 8–17% ở giây 3–7 sau khi đổi trạng thái qua menu chuột phải; 0–2% sau 15 s. Chưa tách được ảnh hưởng của menu. |
| Một tiến trình app | PASS | `pgrep`: một `OSWidget`, một `OSWidgetWidget` |

## Lỗi widget lớn

- **Hiện tượng.** Widget `OSWidgetItems` cỡ `systemLarge` (344×344 theo log của NotificationCenter) trên desktop chỉ có màu nền. Widget medium cạnh bên vẽ đúng.
- **AX.** Cửa sổ của nó có đủ cây phần tử ("What's up", "20 mới", 15 nút), nhưng mọi phần tử có chiều rộng 0, và số "mới" cũ hơn số thật.
- **Tái hiện.** Lỗi còn sau khi `pkill -x OSWidgetWidget` và nạp timeline mới.
- **Log.** Không có lỗi render nào. Khi có người bấm lên nó, NotificationCenter ghi "Tapped widget was not flagged as visible" (`nc-large-errors.txt`).
- **Layout không có lỗi.** Render offscreen cùng view ở 344×344 vẽ đủ nội dung (`render-344/widget-items-large-*.png`), nên lỗi nằm ở lúc chạy thật trên desktop.
- **Liên hệ lượt trước.** Có thể đây chính là "không có nút đọc nào hết" mà người vận hành gặp ở lượt nghiệm thu trước.
- **Đề xuất.** Mở một phiên debug. Phiên đó cũng nên thử gỡ widget lớn rồi thêm lại: cửa sổ widget vẫn mang tên cũ "OS Widget", tức đây là instance được thêm từ bản cũ.

## Các mục theo dõi thêm

| Mục | Kết luận |
|---|---|
| Tên trong Login Items | Vẫn là "OSWidget" vì lấy từ tên file `.app`. Muốn đổi thì phải đổi tên bundle khi cài, hoặc chấp nhận như hiện nay. Cần người vận hành quyết. |
| CPU thanh đếm ngược popup | 4–12% trong 30 s popup hiện, sau đó về 1–2%. Chấp nhận được. |
| Tư thế Peek trên widget vocab | Dùng chung `PeekMood` với widget items: unread khi còn mục chưa đọc, idle khi đã đọc hết (render). |
| Cung offline bị cắt | Khung 18 pt không cắt cung. Khi có chấm chưa đọc, vòng trong suốt quanh chấm xoá đầu phải của cung (`render/offline-badge-ring-cut-diff-8x.png`). Lỗi nhỏ về hình. |
| Thời gian tương đối bằng tiếng Anh | Đúng vậy ("24 seconds", "3 minutes") vì locale máy là `en_VN`. Widget lớn render offscreen theo `vi_VN` thì ra tiếng Việt. |
| Mục mới nhất cũ thu gọn khi có mục mới lúc danh sách đang mở | Có: mục cũ thành một hàng thu gọn và vẫn chưa đọc. Vị trí cuộn giữ nguyên, không nhảy lên mục mới (`c37.png`). Hợp lý. |

## Đã khôi phục

- Chế độ tối: bật như ban đầu.
- Reduce Motion: tắt như ban đầu (kiểm bằng `NSWorkspace`).
- Chế độ yên lặng: tắt.
- Các app bị ẩn để chụp widget đã hiện lại. System Settings và TextEdit đã đóng.
- Khung cửa sổ lớn trả về (306,103).
- `caffeinate` của phiên đã dừng.
- Mục thử trên server đã xoá hết.
- Còn đúng một tiến trình app và một extension widget; không còn tiến trình nào của phiên.
- Không đụng token, App Group hay cài đặt mạng. Không in giá trị bí mật nào.

## Câu hỏi chưa giải quyết

- Khi nhìn desktop, widget What's up cỡ lớn có hiện nội dung không, hay chỉ là một ô trống?
- Có chấp nhận Login Items hiện "OSWidget" (tên file) không?
