# Báo cáo cook: đổi tên file app thành What's up.app

Ngày 2026-12-01, nhánh `feat/whats-up-app-name`, worktree `/Users/onedayin20902/personal/os-widget-whats-up-app-name`, tách từ main `73cd4cf`.

## Kết quả

App đã cài là `/Applications/What's up.app`, `/Applications/OSWidget.app` không còn. System Settings → Login Items (đọc qua AX) hiện "What's up" ở cả "Open at Login" và "Allow in the Background", không còn "OSWidget". App sync ngay sau khi cài, không hỏi cấu hình. Widget trên desktop vẫn vẽ, không cần gỡ và thêm lại.

Một điểm chưa đạt đúng chữ của tiêu chí: `sfltool dumpbtm` vẫn còn đúng một bản ghi cho `local.oswidget.app`, URL đã là đường dẫn mới, nhưng trường `Name` vẫn là `OSWidget` (xem mục "Còn mở").

## Thay đổi

| File | Thay đổi |
|---|---|
| `apps/macos/project.yml` | Target `OSWidget`: `PRODUCT_NAME: "What's up"`, `PRODUCT_MODULE_NAME: OSWidget`, `EXECUTABLE_NAME: OSWidget`. |
| `OSWidgetKit/.../Config/LoginItemMigration.swift` (mới) | Hàm thuần `action(configured:storedPath:currentPath:userChoice:)` trả `none`, `registerFirstLaunch` hoặc `reregister`. |
| `OSWidgetKit/Tests/.../LoginItemMigrationTests.swift` (mới) | 5 test cho năm trường hợp của phase. |
| `apps/macos/App/LaunchAtLogin.swift` | Lưu `launchAtLoginPath` và `launchAtLoginChoice`; khi đường dẫn bundle đổi thì `unregister()` (bỏ qua lỗi) rồi `register()`, ghi log `login.migrate from=<old|none> status=…`. `setEnabled` ghi lựa chọn của người dùng; chỗ gọi ở `MenuBarController` và `StatusMenu` không đổi. |
| `docs/setup-guide.md` | Khối cài: thoát app theo bundle id, `lsregister -u` và xoá `/Applications/OSWidget.app` nếu còn, cài và mở `"/Applications/What's up.app"`; khối kiểm, đường dẫn `pluginkit` kỳ vọng, đoạn "Thêm widget", ví dụ "Gỡ widget trùng". |
| `docs/architecture.md` | Dòng target widget và đoạn "Mọi định danh kỹ thuật giữ nguyên" (đoạn này nói file app và Login Items vẫn là `OSWidget`, nay sai). |
| `apps/macos/README.md` | Đoạn mở đầu. |
| `scripts/acceptance-widget.sh` | Biến `app_path`/`old_app_path`; đường dẫn `.appex`, SINCE mặc định của `large-draw`, lời nhắc mở app; preflight FAIL khi còn `/Applications/OSWidget.app` hoặc `pluginkit` có hơn một plug-in. |
| `scripts/acceptance-menu-bar.sh` | Chỉ dòng cảnh báo "start … first". |

## Bằng chứng

**Spike (bước 1, Debug, `CODE_SIGNING_ALLOWED=NO`).** Sản phẩm `Build/Products/Debug/What's up.app`; `CFBundleExecutable` `OSWidget`; `Contents/MacOS/` có `OSWidget`, `OSWidget.debug.dylib`, `__preview.dylib`; `CFBundleName` "What's up"; `Contents/PlugIns/OSWidgetWidget.appex` với bundle id `local.oswidget.app.widget`; scheme vẫn `OSWidget`. `EXECUTABLE_NAME` được tôn trọng, nên tiến trình vẫn là `OSWidget` và không phải sửa `pgrep` hay predicate log.

**Test.** `LoginItemMigrationTests` lỗi biên dịch trước khi có kiểu (`cannot find 'LoginItemMigration' in scope`), đạt sau khi cài đặt. `swift test`: 371 test trong 35 suite, 0 lỗi.

**Build.** `xcodebuild … -configuration Debug -allowProvisioningUpdates` trên nhánh: BUILD SUCCEEDED; derived data đã xoá. Release trong khối cài: BUILD SUCCEEDED.

**Script.** `bash -n` đạt cho cả hai script. Thử âm trên bản sao tạm: preflight FAIL khi đường dẫn app cũ tồn tại, và FAIL "pluginkit lists 2 widget plug-ins" khi đếm sai cách (kiểm rằng nhánh đếm hoạt động; cách đếm thật lọc dòng `OSWidgetWidget.appex` vì `pluginkit` in thêm dòng tổng `(1 plug-in)`).

**grep.** `grep -n 'OSWidget\.app' docs/setup-guide.md docs/architecture.md apps/macos/README.md scripts/*.sh` chỉ còn ba dòng gỡ đường dẫn cũ trong khối cài và hai dòng của kiểm preflight (chú thích và `old_app_path`).

**Di chuyển trên MacBook (2026-12-01 11:50–11:52).** Bản sao lưu: `ditto` sang `/private/tmp/claude-501/-Users-onedayin20902-personal-os-widget/23e809cb-6484-46f1-810a-79acf88372f6/scratchpad/backup/OSWidget.app` (5,6 MB, `codesign --verify` đạt). Khối cài chạy đúng như trong setup guide.

| Kiểm | Trước | Sau |
|---|---|---|
| `/Applications` | `OSWidget.app` | `What's up.app`; `test -d "/Applications/What's up.app" && test ! -e /Applications/OSWidget.app` đạt |
| Info.plist bản cài | | `CFBundleExecutable` `OSWidget`, `CFBundleIdentifier` `local.oswidget.app`, appex `local.oswidget.app.widget`; `codesign --verify --deep --strict` đạt |
| `pluginkit -m -v -i local.oswidget.app.widget` | 1 dòng, `/Applications/OSWidget.app/…` | 1 dòng, `/Applications/What's up.app/Contents/PlugIns/OSWidgetWidget.appex` |
| `sfltool dumpbtm` (chỉ mục `local.oswidget`) | 1 bản ghi, Name `OSWidget`, URL `/Applications/OSWidget.app`, `[enabled, allowed, notified]` | 1 bản ghi, Name `OSWidget`, URL `/Applications/What's up.app`, `[enabled, allowed, notified]` |
| Login Items qua AX | "OSWidget" ở Open at Login và Allow in the Background | "What's up" ở cả hai, không còn "OSWidget" |
| Log | | 11:51:14.318 `login.set enabled=true status=…(rawValue: 1)`, 11:51:14.344 `login.migrate from=none status=…(rawValue: 1)` (1 = enabled), 11:51:15.083 `sync.applied seq=968..987 new=0`, `sync.status state=ok`; không có `not_configured` |
| `scripts/acceptance-widget.sh preflight` | | exit 0, tiến trình widget khớp file đã cài |
| `scripts/acceptance-widget.sh large-draw` | | PASS: 1 cửa sổ lớn, 1 chữ "What's up", 16 nút rộng hơn 0, 0 dòng NaN, không có crash report mới |

Không có hộp thoại Keychain hay yêu cầu duyệt Login Items. Không dùng `sfltool resetbtm`, không gỡ mục Login Items nào bằng tay, không gỡ hay thêm lại widget.

## Còn mở

1. **Trường `Name` của bản ghi BTM vẫn là `OSWidget`.** Background Task Management giữ bản ghi theo định danh `2.local.oswidget.app` và cập nhật URL khi app `unregister` rồi `register`, nhưng không đổi tên đã lưu. System Settings, nơi người dùng thấy, đã đọc "What's up". Đề xuất: chấp nhận tiêu chí này theo những gì System Settings hiện, và để phase 7 xem lại `sfltool dumpbtm` sau một lần đăng xuất hoặc khởi động lại; ép đổi tên chỉ có cách xoá bản ghi (`sfltool resetbtm`, cấm vì xoá mục của mọi app).
2. **Người đã tắt "Mở khi đăng nhập" trước bản này.** Lựa chọn tắt trước đây không được ghi lại, nên ở lần chạy đầu sau khi đổi tên, máy đó sẽ được đăng ký lại (đúng như phase quy định cho trường hợp "chưa có đường dẫn, chưa có lựa chọn"). Trên MacBook này mục đang bật nên không ảnh hưởng.
3. Bản sao lưu nằm trong scratchpad của phiên, mất khi khởi động lại máy; nếu cần giữ lâu hơn, chép đi nơi khác trước khi khởi động lại.
