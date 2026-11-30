# Review: popup chào khi có tin mới

Nhánh `feat/arrival-greeting` (25a1487, 1249f55), xuất phát từ `a6df47d`. Đã merge vào main ở `037ec37`.

## Kết luận
Không có lỗi cần sửa. Nhánh đúng yêu cầu của pha, nên merge thẳng, không thêm commit sửa nào.

## Đã kiểm tra
- Lời chào theo loại tin đúng từng chữ: notification "<source> có tin cho bạn", vocab "Từ mới giờ này nè", generic "<source> vừa gửi báo cáo", loại lạ "Có tin mới cho bạn" (`Greeting.swift`).
- Lời mở đầu chọn từ "What's up!", "Yo!", "Ê!", "Hey!", bỏ lời trước đó ra khỏi danh sách nên không bao giờ lặp; khi chưa có lời trước (hoặc lời trước không nằm trong danh sách) thì cả bốn đều có thể ra. Nguồn ngẫu nhiên được truyền vào (`opener(previous:using:)`).
- Popup vẫn không lấy focus: `PopupPanel` giữ `.nonactivatingPanel`, `canBecomeKey == false`, hiện bằng `orderFrontRegardless()`; không có `makeKey` hay `activate` mới. Không có âm thanh. Vẫn một popup, dòng "+N" giữ nguyên, nút đóng chỉ gọi `close(reason:)` nên không đánh dấu đã đọc.
- Thanh đếm ngược đọc thẳng `PopupCountdown` qua `PopupCountdownModel`; không có timer thứ hai. `TimelineView` dừng khi countdown tạm dừng (con trỏ ở trong) hoặc khi popup đóng (`countdown = nil`), và chạy lại khi `resume` đặt deadline mới.
- Model quan sát chỉ có một bản do `PopupController` giữ; khi đóng popup, countdown về `nil`, close timer bị huỷ, thanh đếm ngược ngừng vẽ theo thời gian.
- Màu: dải Aurora và mặt Peek lấy `themeClock.palette`, chữ và thanh đếm ngược dùng `Palette.ink(for: colorScheme)`, nên theo sáng/tối. `ThemeClock` được truyền qua `.environment`.
- Nút đóng trong dải chào vẫn bấm được (hosting view nhận first mouse), dòng "+N" không bị cắt vì popup dùng `fixedSize` theo chiều dọc và panel lấy `fittingSize`. Chấp nhận thay đổi bề rộng 32 px theo quyết định của supervisor.
- `PopupPolicyTests` không đổi.

## Kiểm tra đột biến
Đổi `openers.filter { $0 != previous }` thành `openers`: `GreetingTests` fail (59 issue, gồm `openerNeverRepeatsThePrevious` và `systemGeneratorNeverRepeatsAcrossManyRounds`). Đã hoàn lại, test qua.

## Kết quả chạy
- Trên nhánh: `swift test` 268 test, 24 suite, đều qua.
- Trên main sau merge: `swift test` 268 test đều qua; `xcodegen generate` rồi `xcodebuild` (scheme OSWidget, Debug, derived data tạm) BUILD SUCCEEDED; thư mục derived data đã xoá.
- Không cài lên /Applications/OSWidget.app. Các kiểm tra thủ công chuyển sang lượt kiểm tra cuối trên MacBook.

## Ghi chú nhỏ (không chặn)
- Khi có tin mới đến lúc popup đang mở, lời mở đầu đổi sang một lời khác. Hợp với quy tắc "không lặp hai lần liền".
- `TimelineView(.animation)` vẽ lại mỗi khung hình trong 30 giây; có thể giảm tần số nếu sau này thấy tốn CPU.
