# Review: prompt tiêu chí 6

Ngày: 2026-12-01. Nhánh `fix/menu-bar-criterion-6-prompt` (commit `6a1ce1f`).

## Kết quả

Không có phát hiện nào cần sửa. Nhánh đã được gộp vào `main` bằng `--no-ff` (merge `239ed55`).

## Đã kiểm tra

- Diff `main...nhánh` chỉ đổi `check_6`, dòng usage của tiêu chí 6 và báo cáo cook. Envelope, logic chờ và dọn dẹp giữ nguyên. `bash -n` đạt; grep "Unknown kind|title and summary|unknown kind" không còn kết quả.
- Nội dung hiển thị, đối chiếu với mã nguồn: popup (`CardView` → `VocabCardView`) và danh sách thu gọn (`CompactVocabView`) hiện từ, IPA, loại từ, nghĩa đầu tiên và không hiện `summary`. `summary` chỉ hiện trong `ItemDetailContent`, được dùng bởi `ExpandedItemCard` và `DetailWindowView`. Câu hỏi "the summary appears in the expanded card or the detail window" vì vậy khớp với thực tế.
- Trên `main` sau merge: `swift test` 351 test trong 31 suite đạt; `xcodegen generate` và `xcodebuild` Debug với derived data tạm: BUILD SUCCEEDED (đã xóa thư mục tạm).
- Không chạy script acceptance với server.

## Câu hỏi chưa giải quyết

- Nếu muốn summary hiện ngay trên thẻ thu gọn, đó là thay đổi giao diện cần quyết định riêng; phase 7 chỉ cần xác nhận mở thẻ để thấy summary.
