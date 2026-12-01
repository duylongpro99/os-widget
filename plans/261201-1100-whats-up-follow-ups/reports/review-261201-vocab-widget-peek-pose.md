# Review: tư thế Peek của widget vocab

## Kết luận

Không có phát hiện nào cần sửa. Nhánh đã được merge vào main bằng `--no-ff`.

## Đã kiểm tra

- `PeekMood.vocabPose(for:)` đúng yêu cầu: không có snapshot → `offline`; không có vocab → `quiet`; từ chưa đọc → `unread`; từ đã đọc → `idle`, bất kể các mục khác. Quy tắc của widget items giữ nguyên (chuyển nguyên văn sang package).
- `latestVocab` luôn là mục vocab đã giải mã được, nên view không bao giờ có tư thế `idle`/`unread` mà lại hiện "Chưa có từ nào".
- Timeline: `WidgetReloader` dựng `WidgetSnapshot` (Hashable, gồm `latestVocab` với `readAt`) và gọi reload cho mọi kind trong `WidgetKind.all`. Chỉ đổi trạng thái đọc của từ cũng làm snapshot khác đi, nên widget vocab được tải lại.
- Render ngoài màn hình (harness ngoài repo, đã xóa) build từ `git archive` của main và của nhánh, light, ocean theo khung giờ hiện tại:
  - vocab small và medium: từ đã đọc cùng các mục khác chưa đọc → Peek nghỉ, mắt tròn (main: giống nhau, hình khác nhau ở nhánh); từ chưa đọc, mọi mục khác đã đọc → mắt cong vui, không đổi; không có vocab → Peek ngủ "z" (main: Peek vui); không snapshot → cung đứt nét, không đổi.
  - items medium và large (hai kịch bản): giống main từng byte.
  - Renderer vẽ nền trong suốt nên ảnh xem trên nền đen; hình Peek và bố cục đọc được.

## Sau merge trên main

- `swift test`: 366 tests trong 34 suites, 0 lỗi.
- `xcodegen generate` và `xcodebuild` Debug (derived data tạm, đã xóa): BUILD SUCCEEDED.
- Worktree và nhánh `fix/vocab-widget-peek-pose` đã xóa.

## Câu hỏi còn mở

Không có.
