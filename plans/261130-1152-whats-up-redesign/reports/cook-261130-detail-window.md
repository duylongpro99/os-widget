# Cook: cửa sổ chi tiết

Kết luận: xong phần cửa sổ chi tiết trên nhánh `feat/detail-window`, chưa merge. Test và build đều qua; kiểm tra trên màn hình thật để dành cho lượt cuối trên MacBook.

## Đã làm
- `DetailSelection` (OSWidgetKit/Detail): kiểu thuần quyết định mục đang xem. `show`, `step(.previous/.next)` dừng ở hai đầu, `reconcile` chọn mục kề khi mục đang xem bị xoá hoặc hết hạn (ưu tiên mục bên dưới, rồi mục bên trên), không đổi chọn khi có mục mới đến hoặc mục khác biến mất, và chọn mục đầu tiên đến sau khi danh sách từng trống. Mỗi hàm trả về id vừa được hiện để cửa sổ đánh dấu đã đọc đúng mục đó. 17 test viết trước.
- `DetailWindowController`: một cửa sổ dùng lại, tiêu đề "What's up", 900 × 620, tối thiểu 640 × 420, lưu khung bằng `setFrameAutosaveName` (lần đầu thì căn giữa), Esc đóng (`cancelOperation`), đóng cửa sổ thì xoá lựa chọn. Mở cửa sổ kích hoạt app.
- `DetailWindowView`: `NavigationSplitView`; sidebar 250 pt liệt kê mục hiển thị (chưa đọc in đậm, mục chọn tô theo palette); khung chi tiết có dải Aurora (tiêu đề 32 pt, từ vựng 52 pt), `ItemDetailContent` cỡ chữ 16 pt, tối đa 720 pt rộng, rồi các hành động: đánh dấu đã/chưa đọc, mở liên kết, xoá. Nút tin trước/sau trên thanh công cụ, phím ↑/↓. Trạng thái trống có Peek. Palette qua `ThemeClock`, sáng/tối theo macOS.
- `DetailWindowModel` đánh dấu đã đọc khi hiện một mục, chỉ khi `isRead == false` (cả khi chuyển bằng nút hoặc phím).
- `MenuBarController.openDetail` đóng popover rồi mở cửa sổ.

## Lệch so với yêu cầu
- Sửa nhỏ `ItemDetailContent`: thêm tham số `textScale` (mặc định 1, danh sách không đổi) vì kiểu chữ cố định 14/13 pt không cho phép chữ lớn hơn từ bên ngoài. Hướng tương thích ngược.
- Danh sách mục hết hạn chỉ được cập nhật khi store thay đổi (store không có bộ hẹn giờ hết hạn, danh sách dưới icon cũng vậy); mục hết hạn đúng lúc không có thay đổi nào sẽ được thay khi sync tiếp theo.

## Kiểm tra
- `swift test`: 344 test, 29 suite, đều qua (327 cũ + 17 mới).
- `xcodegen generate` và `xcodebuild` Debug (app và widget) thành công với derived data tạm, đã xoá. Chỉ có cảnh báo cũ ở `CompactVocabView`.
- Render offscreen bằng harness ngoài repo (đã xoá): sáng với từ vựng, tối với thông báo, sau khi xoá mục đang xem, và trống. Bố cục khớp mẫu thiết kế; mục xem xong thành đã đọc (số chưa đọc đúng), xoá mục đang xem chuyển sang mục kề, danh sách trống ra `nil`.
- Không có ID kế hoạch, giai đoạn hay quyết định trong code, test hay commit.

## Để lượt cuối trên MacBook
- Mở từ cả ba nơi (⤢, bấm đúp, "Xem tiếp trong cửa sổ lớn").
- ↑/↓ khi sidebar đang có focus và khi không; Esc; khung được nhớ sau khi khởi động lại; xoá mục đang xem.
- Phím ↑/↓ khai báo bằng `keyboardShortcut` không có phím bổ trợ: cần xác nhận không tranh với cuộn trong khung chi tiết.

## Câu hỏi mở
- Không có.
