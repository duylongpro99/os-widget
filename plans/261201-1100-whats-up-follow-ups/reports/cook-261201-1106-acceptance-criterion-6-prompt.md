# Báo cáo: prompt tiêu chí 6

Ngày: 2026-12-01. Nhánh: `fix/menu-bar-criterion-6-prompt`, từ `main` tại `1365bec`.

## Kết quả

Prompt tiêu chí 6 trong `scripts/acceptance-menu-bar.sh` không còn nói "unknown kind" hay "title and summary". Nó hỏi về từ "serendipity" và dòng tóm tắt của thẻ vocab. Không có thay đổi nào trong app.

## Thay đổi

- `scripts/acceptance-menu-bar.sh`:
  - Chú thích cách dùng của tiêu chí 6: "A vocab item shows its word "serendipity" and its summary line, with no error."
  - Tiêu đề: "6. Vocab card shows the word and the summary".
  - Trường `summary` của envelope: "summary line must show" (trước đó "title and summary must show").
  - Câu hỏi cho người vận hành: thẻ vocab cho 'serendipity' có hiện từ và tóm tắt 'summary line must show' không, không có lỗi.
  - PASS và FAIL: nhãn "6 vocab card" và nội dung thông báo mới.
  - Envelope đã publish, logic chờ và dọn dẹp giữ nguyên.

## Kiểm tra

- `bash -n scripts/acceptance-menu-bar.sh`: đạt.
- `awk` lấy thân `check_6` rồi grep "Unknown kind\|title and summary": không có kết quả (trước khi sửa có 6 dòng khớp trong file).
- `cd apps/macos/OSWidgetKit && swift test`: 351 test trong 31 suite, đạt.
- `xcodegen generate` và `xcodebuild -configuration Debug -allowProvisioningUpdates -derivedDataPath <thư mục tạm>`: BUILD SUCCEEDED. Thư mục dữ liệu dẫn xuất tạm đã xóa. `OSWidget.xcodeproj` được sinh ra nằm trong `.gitignore`.
- Không chạy script acceptance nào với server. Chưa chạy được xác minh trên thiết bị; đó là bước kiểm tra sau cùng.

## Ghi chú về nội dung hiển thị

Thẻ vocab trong popup và danh sách thu gọn (`VocabCardView`, `CompactVocabView`) hiện từ, IPA, loại từ và nghĩa đầu tiên. Chúng không hiện trường `summary` của item. Trường `summary` chỉ hiện trong thẻ mở rộng của danh sách và cửa sổ chi tiết (`ItemDetailContent`), phía trên phần nội dung vocab. Câu hỏi vì vậy yêu cầu người vận hành mở thẻ để thấy tóm tắt. Nếu muốn tóm tắt hiện ngay trên thẻ thu gọn, đó là thay đổi giao diện nằm ngoài lần sửa này và cần quyết định riêng.

## Câu hỏi chưa giải quyết

- Yêu cầu ghi "the summary line" nhưng thẻ thu gọn không hiện summary. Lần sửa này giữ theo yêu cầu và ghi rõ cách kiểm tra. Bước xác minh trên thiết bị cần xác nhận cách làm này.
