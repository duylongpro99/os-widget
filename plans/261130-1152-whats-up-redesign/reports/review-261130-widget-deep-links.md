# Review: liên kết sâu từ widget

## Kết quả
Không có lỗi nào cần sửa. Nhánh `feat/widget-deep-links` (ad15386, 7b00fab, 9120ac0) đã được gộp vào main bằng commit gộp 69fae8c (`--no-ff`). Worktree và nhánh đã được xoá.

## Đã kiểm tra
- `DeepLink`: chỉ tạo và đọc `whatsup://item/<id>`. Id được mã hoá như một đoạn đường dẫn, dấu `/` thành `%2F`. Test đi-về nguyên vẹn với id có dấu cách, `/`, `?#`, `%`, tiếng Việt, `+&=`, `..` và `:@`. Mọi URL khác trả về nil: sai scheme, sai host, thừa đoạn đường dẫn, id rỗng, query, fragment, user hoặc port.
- `CFBundleURLTypes` chỉ nằm ở target app, scheme `whatsup`. `App/Info.plist` đã được tạo lại và commit; chạy `xcodegen generate` lại trên main không làm đổi tệp nào.
- `application(_:open:)`: lấy URL hợp lệ đầu tiên trong danh sách và bỏ qua URL không phải liên kết mục. Nếu id không có trong danh sách, `showList(focus:)` vẫn mở danh sách nhưng không focus (`focus` trả về `.none` khi id không hiển thị). Việc đánh dấu đã đọc theo đúng quy tắc mở-rộng-là-đọc, không thêm quy tắc mới.
- `pendingFocus` (phần cook thêm vào, được chấp nhận): giá trị được xoá trước khi gọi `showList`, nên không thể chạy hai lần. Đây là biến của đối tượng nên không sống sang lần khởi động sau. Store nạp `store.json` đồng bộ khi khởi tạo, nên lúc áp dụng `pendingFocus` danh sách đã có mục.
- Widget: mục nổi bật, nút "Xem chi tiết" và các dòng đều là `Link`. Widget nhỏ và widget từ vựng dùng `widgetURL`. Nút "Đã đọc" và nút xoá vẫn là intent và nằm cạnh `Link`, không nằm bên trong.
- Không đổi định danh nào: `git diff e4112c7 -- apps/macos | grep -E '^[-+].*(PRODUCT_BUNDLE_IDENTIFIER|APP_GROUP|Keychain)'` trả về rỗng.
- Commit message và tệp mới không chứa ID của plan, phase hay quyết định.

## Kiểm tra đột biến
Đổi điều kiện host trong `DeepLink.itemID(from:)` thành `parts.host != nil`: `DeepLinkTests` thất bại 3 lần (`whatsup://items/a`, `whatsup://other/a`, ...). Đã hoàn lại, cây làm việc sạch.

## Kết quả chạy
- `swift test` trên nhánh: 333 test trong 29 suite đều đạt.
- `swift test` trên main sau khi gộp: 333 test trong 29 suite đều đạt.
- `xcodegen generate` rồi `xcodebuild` Debug với derived data mới: BUILD SUCCEEDED. `plutil -p` trên Info.plist của app đã build liệt kê `CFBundleURLTypes` với scheme `whatsup`. Đã xoá derived data tạm.

## Còn lại cho lượt kiểm tra cuối trên MacBook
Các thao tác chạm tay đã chuyển sang lượt kiểm tra cuối, vì bản cài ở /Applications đang chạy cùng bundle id: chạm mục nổi bật, một dòng và widget từ vựng; chạm nút đọc và xoá (chỉ chạy intent, không mở app); `open "whatsup://item/unknown"` (chỉ mở danh sách).

## Câu hỏi chưa giải quyết
Không có.
