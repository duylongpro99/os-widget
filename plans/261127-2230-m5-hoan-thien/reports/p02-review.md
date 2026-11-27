# Báo cáo review: popup "+N" chỉ đếm mục còn hiện

Nhánh `popup-count-visible-items` (đầu nhánh 28e964b). Kết quả: đạt, không có lỗi cần sửa trên nhánh.

## Đối chiếu yêu cầu
1. `PopupDecision.show` mang `Set<Item.ID>`, `othersCount` tính từ tập: đạt.
2. `merge` hợp hai tập, thêm mục đang hiện cũ, bỏ mục mới nhất, không trùng: đạt.
3. `prune` cắt mục đã đọc, đã xoá, hết hạn theo `store.visibleItems` chưa đọc; `PopupController` quan sát `store.items` và vẽ lại "+N", về 0 thì nút ẩn mà không khởi động lại đếm ngược: đạt.
4. Mục đang hiện biến mất thì đóng với `popup.closed reason=removed`: đạt.
5. Log `popup.shown … others=<n>` giữ định dạng: đạt.

## Đọc `PopupController`
- Không có vòng giữ: cả hai `withObservationTracking` và các closure dùng `[weak self]`.
- Quan sát chạy trong `Task { @MainActor }` nên nằm trên main actor, và chạy sau khi thay đổi kho đã hoàn tất.
- Quan sát gắn với vòng đời controller (như quan sát `announcement`), không gắn với popup; khi popup đóng, `pruneShowing` thoát ngay vì `showing == nil`.
- Không đóng hai lần: `close` có `guard showing != nil`. Bấm thẻ gọi `markRead` rồi `close(click)`; vòng prune sau đó thấy `showing == nil` nên không ghi thêm `removed`.

## Mục announce debug (không nằm trong kho)
- Mục đang hiện không bao giờ bị đếm vào "+N": `merge` bỏ nó khỏi others; khi nó bị thay, nó vào others nhưng `prune` trong `handle` dùng `known` (kho cộng mục vừa announce) nên bị loại vì không có trong kho.
- Mục thật đã xoá vẫn bị loại: chỉ mục có trong `announcement.items` được thêm vào `known`, và `decide` đã bỏ mục đã đọc, đã xoá, hết hạn.
- Lưu ý chỉ ở bản DEBUG: popup của mục debug đóng với `removed` ở lần thay đổi kho kế tiếp vì `pruneShowing` chỉ dùng kho. Không ảnh hưởng bản Release; chấp nhận.

## Kiểm đột biến
Trên nhánh, sửa tạm rồi khôi phục (cây làm việc sạch sau đó); `swift test` ở mã gốc: 194 pass.
- `prune` không còn giao với tập hiện hữu: `pruneDropsOthersTheStoreNoLongerShowsUnread` fail.
- `merge` không còn bỏ mục mới nhất khỏi others: `mergingTheSameItemTwiceDoesNotRaiseTheCount` và `mergeDoesNotCountTheShowingItemTwice` fail.

## Giới hạn đã biết
- Hết hạn theo thời gian không làm "+N" cập nhật cho đến khi kho đổi (đã chấp nhận). Bù lại popup tự đóng sau 30 giây, và mục hết hạn bị loại ở lần kho đổi kế tiếp.
- Quan sát kho và đường đóng `removed` chưa có test tự động; kiểm trên app thật ở Phase 6.

## Câu hỏi chưa giải quyết
Không có.
