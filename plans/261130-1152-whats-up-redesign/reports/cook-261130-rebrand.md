# Báo cáo: đổi tên thành "What's up" (phase 2)

Ngày: 2026-11-30. Nhánh: `feat/whats-up-name`. Worktree: `/Users/onedayin20902/personal/os-widget-whats-up-name`. Commit đổi tên: `7e3abeb`.

## Kết quả

Mọi chuỗi giao diện người dùng nhìn thấy "OS Widget" đã đổi thành "What's up": tên trong menu Edit, tiêu đề cửa sổ Cài đặt, tiêu đề popup, tiêu đề danh sách mục, mục "Thoát" trong menu trạng thái, mô tả accessibility của icon thanh menu, thông điệp trạng thái trống của widget và tên widget trong thư viện widget. `CFBundleDisplayName` và `CFBundleName` của app và widget được đặt thành "What's up" trong `project.yml`. `xcodegen generate` đã tạo lại `App/Info.plist` và `Widget/Info.plist`; diff của hai plist chỉ có hai khóa đó.

## Kiểm tra

- `grep -rn "OS Widget" apps/macos --include=*.swift --include=*.yml --include=*.plist`
  - Trước: 14 dòng, tất cả là chuỗi hiển thị.
  - Sau: không có dòng nào (exit 1).
- `cd apps/macos/OSWidgetKit && swift test`: 239 test trong 22 suite, đều pass. Không có test nào bị sửa, và không có test nào flaky.
- `xcodegen generate && xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Debug -allowProvisioningUpdates build`: `** BUILD SUCCEEDED **`. Derived data nằm trong thư mục scratchpad của phiên, không nằm trong worktree.
- Bundle đã build: `CFBundleIdentifier` của app là `local.oswidget.app`, của widget là `local.oswidget.app.widget`; `CFBundleDisplayName` và `CFBundleName` của cả hai là "What's up".
- Kiểm tra định danh: `git diff main -- apps/macos` không có dòng nào thêm hoặc xóa cho `PRODUCT_BUNDLE_IDENTIFIER`, `APP_GROUP_ID`, entitlements, Keychain hay `PRODUCT_NAME`. Các dòng khớp với `PRODUCT_NAME` đều là dòng `-` của `CFBundleName: $(PRODUCT_NAME)` đã được thay bằng tên hiển thị, đúng như chủ ý. Các dòng `AppGroupID: $(APP_GROUP_ID)` chỉ là dòng ngữ cảnh, không đổi.

## Giữ lại có chủ ý

Các chuỗi sau vẫn chứa "OS Widget"/"OSWidget" và không được đổi:

- `local.oswidget.app` trong các `Logger(subsystem:)` và `Notification.Name`: định danh log và thông báo, không hiển thị với người dùng.
- `OSWIDGET_DEBUG_ANNOUNCE` (`App/Popup/PopupController.swift`, dòng 234–247): tên biến môi trường cho chế độ gỡ lỗi. Chuỗi mẫu "Mục mẫu do OSWIDGET_DEBUG_ANNOUNCE tạo." chỉ xuất hiện khi bật biến này. Đây là công cụ dành cho nhà phát triển.
- `OSWidgetWidgetBundle` (`Widget/OSWidgetWidgetBundle.swift`): tên kiểu.
- `bundleIdPrefix`, tên project và target, `PRODUCT_NAME` (`OSWidget.app`), module `OSWidgetKit`: đều nằm ngoài phạm vi đổi tên.

Chưa kiểm tra: `apps/macos/README.md` và tài liệu trong `docs/` có thể vẫn ghi "OS Widget". Brief giới hạn grep vào Swift, yml và plist, và phase 9 xử lý tài liệu, nên phần này không được sửa.

## Login Items và thư viện widget (chưa kiểm tra)

Phase 2 bước 4 cần kiểm tra trên máy MacBook. Dự kiến: thư viện widget hiển thị "What's up" vì đó là `configurationDisplayName`. Login Items có thể hiển thị "What's up" nhờ `CFBundleDisplayName`, nhưng rủi ro trong phase file vẫn còn: nó có thể hiển thị `OSWidget`, theo tên file `OSWidget.app`. Nếu vậy, việc đổi tên file sản phẩm là non-goal và cần để lại cho sau.

## Không làm trong phase này

- Không cài đè lên `/Applications/OSWidget.app`. Theo quyết định của supervisor, kiểm tra cài đè chuyển sang lượt kiểm tra MacBook cuối.
- Không đổi màu sắc, layout hay định danh.
- Không chạm vào các file `Theme/` của p01, `docs/`, `plans/` (ngoài báo cáo này), Worker, `supabase/` hay `crates/`.

## Câu hỏi còn mở

- Login Items có hiển thị "What's up" hay `OSWidget` trên máy thật không? Cần kiểm tra ở lượt MacBook cuối.
