# Báo cáo: popup chào khi có tin mới

Nhánh `feat/arrival-greeting`, worktree `../os-widget-arrival-greeting-popup`, xuất phát từ `a6df47d`.

## Kết quả
Popup đến giờ mở đầu bằng một dải Aurora theo bảng màu hiện tại: Peek, lời mở đầu và một dòng theo loại tin. Thẻ tin vẫn là `CardView`, bên dưới có thanh đếm ngược 30 giây.

## Đã làm
- `Greeting.swift` (mới): `line(for:)` cho notification, vocab, generic và loại lạ; `opener(previous:using:)` chọn ngẫu nhiên trong "What's up!", "Yo!", "Ê!", "Hey!", không bao giờ trùng lần trước; nguồn ngẫu nhiên được truyền vào để test.
- `PopupContentView.swift`: dải chào (PeekShape tư thế `new`, mặt gradient theo palette, chữ màu `Palette.ink`), nút đóng chuyển lên dải chào, thanh đếm ngược cuối popup.
- `PopupController.swift`: chọn lời mở đầu mỗi lần hiện popup, truyền `themeClock` vào view, giữ `PopupCountdown` làm nguồn cho thanh đếm ngược (`PopupCountdownModel`); tạm dừng/tiếp tục đi theo con trỏ như cũ.
- `PopupPanel.swift`: bề rộng bằng bề rộng thẻ vì không còn cột nút đóng bên cạnh thẻ.
- Không cần sửa `AppDelegate.swift`: `PopupController` đã có `environment.themeClock`.

## Giữ nguyên
Không lấy focus, không âm thanh, một popup, dòng "+N", đóng popup không đánh dấu đã đọc. `PopupPolicyTests` không đổi và đều qua.

## Kiểm tra
- `swift test`: 268 test trong 24 suite, đều qua (258 cũ + 10 mới). `swift test --filter GreetingTests`: 10 test qua. Test viết trước, lúc đó không biên dịch được vì chưa có `Greeting`.
- `xcodegen generate` rồi `xcodebuild ... build` (scheme OSWidget, Debug): BUILD SUCCEEDED. Thư mục derived data tạm đã xoá.
- Không chạy bản debug và không cài lên /Applications.

## Còn lại cho lượt kiểm tra cuối trên MacBook
Đăng một tin mỗi loại và xem lời chào khớp; thanh đếm ngược dừng khi rê chuột vào; focus bàn phím vẫn ở app phía trước; dải Aurora đẹp ở chế độ sáng và tối; lời mở đầu đổi giữa các lần.

## Khác với tài liệu pha
Nút đóng chuyển từ cột bên cạnh thẻ lên dải chào, nên popup hẹp lại 32 px. Đây là hệ quả của thiết kế dải chào, không thêm tính năng.
