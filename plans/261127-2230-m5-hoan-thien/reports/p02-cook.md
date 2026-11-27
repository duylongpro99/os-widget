# Báo cáo cook: popup "+N" chỉ đếm mục còn hiện

Branch `popup-count-visible-items`, worktree `/Users/onedayin20902/personal/os-widget-wt/popup-count-visible-items`.

## Đã làm
- `PopupDecision.show(newest:others:)` mang tập id (`Set<Item.ID>`); `othersCount` là thuộc tính tính từ tập.
- `merge` hợp hai tập, thêm mục đang hiện cũ, bỏ mục mới nhất; cùng một mục tới lại không tăng số.
- `PopupPolicy.prune(_:visibleUnread:)` là hàm thuần: cắt others không còn chưa đọc và còn hiện; mục đang hiện biến mất thì trả `.none(reason: .nothingNew)`.
- `PopupController`: quan sát `store.items`; khi kho đổi thì prune. Mục đang hiện mất thì đóng với `popup.closed reason=removed`; chỉ others đổi thì vẽ lại "+N" (về 0 thì nút ẩn) mà không khởi động lại đếm ngược. Trước khi hiện, quyết định đã merge cũng được prune. Log `popup.shown … others=<n>` giữ nguyên định dạng.
- `PopupContentView` không cần sửa: đã ẩn nút khi `othersCount == 0`.

## Kiểm
- `swift test`: 188 → 194 pass (thêm 6 test: cùng mục merge nhiều lần, mục đang hiện không thành "other", prune bỏ mục đã xoá/đã đọc, prune về 0, mục đang hiện mất, prune giữ nguyên `.none`). Các test merge/decide cũ được sửa theo hợp đồng mới, không xoá kiểm FR-8.
- `cargo test --workspace`: 197 pass.
- `xcodegen generate` + `xcodebuild ... CODE_SIGNING_ALLOWED=NO build` (derived data trong scratchpad): BUILD SUCCEEDED. Không còn tiến trình build.
- `git grep -n "currentOthers + 1" -- apps/macos`: không có kết quả.

## Lệch so với phase
- Test mới không thể "chạy fail trước khi đổi" theo nghĩa đỏ-rồi-xanh: chúng dùng API mới (`others:`, `prune`) nên không biên dịch trên mã cũ. Tính đúng của logic cộng dồn cũ đã được thay bằng kiểm tập (cùng mục merge ba lần vẫn đếm 1).
- Logic trong `PopupController` (quan sát kho, đóng `removed`) không có test tự động vì controller là AppKit; phần quyết định nằm ở `prune` được test. Kiểm trên app thật ở phase 6.
- Quyết định khi hiện được prune theo kho hợp với id của chính lần announce, để mục mẫu của `OSWIDGET_DEBUG_ANNOUNCE` (không nằm trong kho) vẫn hiện; nó sẽ đóng ở lần kho đổi kế tiếp.
- Hết hạn theo thời gian không phát tín hiệu quan sát, nên "+N" chỉ cập nhật khi kho đổi.
