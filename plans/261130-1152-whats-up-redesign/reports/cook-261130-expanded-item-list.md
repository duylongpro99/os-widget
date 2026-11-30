# Báo cáo: danh sách mục với mục mới nhất mở rộng

Nhánh `feat/expanded-item-list`, tách từ main `be4b407`. Danh sách dưới icon giờ có header Peek, mục mới nhất luôn mở đầy đủ (giới hạn 320 pt, mờ dần và nút "Xem tiếp trong cửa sổ lớn"), các mục khác là một dòng bấm để mở tại chỗ.

## Đã làm
- `ListExpansion` (thuần, có test viết trước): mục đầu luôn mở, bật/tắt các mục khác, bỏ id biến mất, `focus(id)`, và mỗi thay đổi trả về `Change`; chỉ `.expanded` mới đòi đánh dấu đã đọc.
- `ItemDetailContent`: nội dung đầy đủ theo loại (tóm tắt, thông báo, các block của generic, từ vựng với mọi nghĩa, ngữ cảnh, chip đồng/trái nghĩa). Cửa sổ lớn sẽ dùng lại.
- `ExpandedItemCard`: dải Aurora theo palette hiện tại (ThemeClock) và sáng/tối của macOS, nội dung, footer (đánh dấu đã/chưa đọc, mở liên kết, ⤢, xoá). Bấm đúp ngoài nút và liên kết mở cửa sổ lớn.
- `CollapsedItemRow`, header Peek có số chưa đọc, giữ banner trạng thái sync.
- `MenuBarController`: popover rộng 410, cao tối đa 600 (gồm header), `showList(focus:)` mở, cuộn tới và nháy viền mục; callback mở cửa sổ hiện chỉ ghi log. Bộ animator icon giữ nguyên.

## Quy tắc đã đọc
Mở rộng một dòng, mở liên kết hoặc mở trong cửa sổ đều gọi `store.markRead` (nếu chưa đọc). Mục mới nhất mở sẵn vẫn chưa đọc. Thu gọn không đổi trạng thái.

## Kiểm tra
- `swift test`: 327 test, 28 suite, đều qua (trước là 312). `--filter ListExpansionTests`: 15 test qua; chạy trước khi có mã nguồn thì lỗi biên dịch như mong đợi.
- `xcodegen generate` rồi `xcodebuild` (app và widget) thành công.
- Render offscreen (harness tạm ngoài repo, đã xoá): sáng/tối, thu gọn/mở, mục dài. Thấy đúng dải Aurora, cắt 320 pt có mờ dần và nút "Xem tiếp", chip và trích dẫn từ vựng, tổng cao 600 pt.

## Lệch so với phase và lý do
- `focus(id)` trên một dòng đang thu gọn cũng đánh dấu đã đọc (coi như người dùng mở nó); mục mới nhất thì không. Phần liên kết sâu có thể đổi nếu muốn khác.
- Giới hạn 320 pt chỉ áp cho mục mới nhất, đúng phase; mục tự mở hiện đầy đủ trong vùng cuộn.
- Mục nào mở cửa sổ (⤢, bấm đúp, "Xem tiếp") đều đánh dấu đã đọc ngay trong danh sách, vì callback cửa sổ chưa có.
- Danh sách dùng `VStack` thay `LazyVStack` để đo chiều cao chính xác cho popover.

## Còn lại cho lượt kiểm tra cuối trên MacBook
Mở app thật: mục mới nhất mở mỗi lần; bài blog dài có mờ dần; mở ba dòng cùng lúc; đánh dấu đã/chưa đọc cập nhật badge, icon và widget; nháy viền khi `showList(focus:)`; bấm đúp không kích hoạt khi bấm liên kết; thời gian hiện theo ngôn ngữ hệ thống (render thử hiện "3 hours").

## Câu hỏi mở
- Có muốn `focus` từ liên kết sâu không đánh dấu đã đọc không?
