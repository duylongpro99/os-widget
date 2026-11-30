# Báo cáo review: đổi tên thành "What's up" (phase 2)

Ngày: 2026-11-30. Nhánh: `feat/whats-up-name` (commit `7e3abeb`, `2d20b62`). Merge vào main: `1977176`.

## Kết luận

Không có finding nào cần sửa. Diff đổi đúng mọi chuỗi người dùng nhìn thấy, không đổi định danh nào, và đã được merge vào main bằng `--no-ff`.

## Đã review

- 11 file trong `apps/macos`: menu ứng dụng và submenu (`EditMenu.swift`), tiêu đề danh sách (`ItemListView.swift`), mô tả accessibility của icon thanh menu (`MenuBarController.swift`), mục "Thoát What's up" (`StatusMenu.swift`), tiêu đề popup (`PopupPanel.swift`), tiêu đề cửa sổ Cài đặt (`SettingsWindow.swift`), tên widget trong thư viện và tiêu đề, thông điệp trống của widget (`ItemsWidget.swift`, `ItemsWidgetView.swift`), `CFBundleDisplayName` và `CFBundleName` của app và widget (`project.yml`, hai `Info.plist`).
- Tìm chuỗi bị grep bỏ sót: tìm không phân biệt hoa thường `os ?widget` trong mọi chuỗi Swift, plist, entitlements và yml; tìm chuỗi bị tách (`"OS " + ...`); tìm file `.strings`/`.xcstrings`/`.stringsdict` (không có); tìm chỗ đọc tên bundle lúc chạy (`CFBundleName`, `processName`, `localizedName`: không có); xem tiêu đề App Intents của widget (không nhắc tên app). Mọi kết quả còn lại là định danh: subsystem Logger, `Notification.Name`, service Keychain `local.oswidget.app`, kind widget `OSWidgetItems`, nhãn queue, biến môi trường `OSWIDGET_*`, tên package, target, module. Đúng với danh sách giữ lại đã được supervisor chấp nhận.
- Việc thay `CFBundleName $(PRODUCT_NAME)` bằng "What's up" là chủ ý. Tên 9 ký tự, dưới giới hạn 15 ký tự của `CFBundleName`.

## Kiểm tra

- `grep -rn "OS Widget" apps/macos --include='*.swift' --include='*.yml' --include='*.plist'`: không có kết quả (trên nhánh).
- `git diff a4fe15f -- apps/macos | grep -E '^[-+].*(PRODUCT_BUNDLE_IDENTIFIER|APP_GROUP|group\.|Keychain|keychain)'`: rỗng.
- `swift test` trong `apps/macos/OSWidgetKit`: 239 test trong 22 suite pass trên nhánh, và 239/22 pass trên main sau merge.
- Trên main sau merge: `xcodegen generate` không tạo thay đổi nào được track; `xcodebuild ... -configuration Debug -allowProvisioningUpdates build` cho `** BUILD SUCCEEDED **` (derived data trong scratchpad của phiên).
- Bundle đã build: app `local.oswidget.app`, widget `local.oswidget.app.widget`; `CFBundleName` và `CFBundleDisplayName` của cả hai là "What's up".

## Chưa kiểm tra

- Cài đè lên `/Applications/OSWidget.app` (token và dữ liệu widget còn giữ) và tên trong Login Items: chuyển sang lượt kiểm tra MacBook cuối theo quyết định của supervisor.

## Câu hỏi còn mở

- Login Items hiển thị "What's up" hay `OSWidget` (theo tên file `OSWidget.app`)? Cần xác nhận ở lượt MacBook cuối.
