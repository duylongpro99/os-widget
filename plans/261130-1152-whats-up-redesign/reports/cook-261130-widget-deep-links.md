# Báo cáo: liên kết sâu từ widget

## Kết quả
Chạm vào mục trong widget mở danh sách dưới icon với mục đó được mở rộng. Đã làm đủ bốn bước của phần việc, không có thay đổi nào ngoài phạm vi.

## Đã làm
- `DeepLink` (OSWidgetKit): tạo và đọc `whatsup://item/<id>`. Id được mã hoá phần trăm như một đoạn đường dẫn (dấu `/` thành `%2F`) nên mọi id đều đi và về nguyên vẹn. Mọi URL khác trả về nil: sai scheme hoặc host, thêm đoạn đường dẫn, id rỗng, có query, fragment, user, password hoặc port. Scheme và host không phân biệt hoa thường.
- Widget: mục nổi bật bọc trong `Link`, nút "Xem chi tiết" là `Link`, mỗi dòng trong widget lớn bọc trong `Link`. Widget nhỏ (đồng hồ tin) và widget từ vựng dùng `widgetURL`.
- Nút "Đã đọc" và xoá vẫn là intent, nằm cạnh `Link` chứ không nằm trong `Link`, nên không kích hoạt liên kết.
- App: `application(_:open:)` đọc URL rồi gọi `showList(focus:)`. Id không có trong danh sách (đã xoá hoặc không tồn tại) mở danh sách không focus; URL không phải liên kết mục bị bỏ qua. Nếu cú chạm khởi động app thì id được giữ lại và áp dụng ngay sau khi menu bar được tạo.
- `project.yml` thêm `CFBundleURLTypes` (scheme `whatsup`) chỉ cho target app; đã tạo lại `App/Info.plist`.

## Kiểm tra
- `swift test --filter DeepLinkTests`: 6 test (35 ca) đạt.
- `swift test` đầy đủ: 333 test trong 29 suite đạt (327 cũ + 6 mới).
- `xcodegen generate` rồi `xcodebuild` Debug: BUILD SUCCEEDED; `plutil -p` trên Info.plist của app đã build liệt kê scheme `whatsup`.
- Không có thay đổi nào chạm PRODUCT_BUNDLE_IDENTIFIER, APP_GROUP hay Keychain.

## Còn lại cho lượt kiểm tra cuối trên MacBook
- Chạm mục nổi bật, một dòng và widget từ vựng: danh sách mở, mục mở rộng và nháy.
- Chạm nút đọc và xoá trong widget: chỉ chạy intent, không mở app.
- `open "whatsup://item/unknown"`: chỉ mở danh sách.
- Chưa chạy app đã build và chưa mở URL nào, vì bản cài ở /Applications đang chạy cùng bundle id.

## Khác với tệp phase
Không có.

## Câu hỏi chưa giải quyết
Hành vi của nút trong `Link` ở widget chỉ xác nhận được trên máy thật; cấu trúc đã tách nút khỏi `Link` để tránh rủi ro.
