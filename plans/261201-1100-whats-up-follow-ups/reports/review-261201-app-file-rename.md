# Review: đổi tên file app thành What's up.app

Ngày 2026-12-01. Nhánh `feat/whats-up-app-name` (đầu `5ea1003`, thêm `2ab8c92` khi review), gộp vào main bằng `9c81f32` (`--no-ff`). Main đã có phase 5 gộp trước (`66db980`); không có xung đột.

## Kết luận

Đạt. Logic đăng ký lại mục đăng nhập đúng với mọi nhánh của phase, khối cài an toàn khi dán vào terminal, script và tài liệu theo đường dẫn mới. Hai thiếu sót nhỏ trong `docs/setup-guide.md` đã sửa trên nhánh trong `2ab8c92`. Không có phát hiện nào cần operator quyết định.

## Kiểm từng nhánh của quyết định

`LoginItemMigration.action` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Config/LoginItemMigration.swift`) và cách `LaunchAtLogin.enableOnFirstLaunch` (`apps/macos/App/LaunchAtLogin.swift`) dùng nó:

| Trường hợp | Hành động | Ghi đường dẫn |
|---|---|---|
| Lần chạy đầu (chưa `configured`) | `registerFirstLaunch`, như trước | khi đăng ký đạt hoặc chờ duyệt |
| Đường dẫn không đổi | `none` | không cần |
| Đường dẫn đổi, lựa chọn bật hoặc chưa có | `unregister` (bỏ qua lỗi), `register`, log `login.migrate` | khi đăng ký đạt hoặc chờ duyệt; lỗi thì thử lại lần chạy sau |
| Đường dẫn đổi, người dùng đã tắt | `none`, không bật lại | có, nên lần sau không xét lại |
| Bản cũ chưa ghi đường dẫn và lựa chọn | `reregister` một lần | như trên |

`setEnabled` (menu) ghi cả lựa chọn và đường dẫn, nên một người tắt "Mở khi đăng nhập" từ bản này trở đi không bao giờ bị bật lại. Ngoại lệ duy nhất là máy đã tắt mục này bằng bản trước khi đổi tên (bản đó không ghi lựa chọn): lần chạy đầu sau khi đổi tên bật lại một lần. Phase quy định đúng như vậy; năm test của `LoginItemMigrationTests` phủ đủ năm trường hợp.

## Khối cài

Thứ tự đúng: thoát app theo bundle id (chỉ khi `pgrep` thấy tiến trình, nên không lỗi khi app không chạy) → `lsregister -u` và xoá `/Applications/OSWidget.app` trong `if [ -e ]` → xoá và `ditto` bản mới → `pkill -x OSWidgetWidget || true` → `open`. Mọi đường dẫn có dấu nháy đơn đều nằm trong nháy kép. Zsh của máy này bật `interactivecomments`, nên chú thích cuối dòng không làm hỏng lệnh khi dán.

## Phát hiện và sửa

1. **`docs/setup-guide.md` (mục "Thêm widget") không nói về trường hợp bật lại một lần.** Đoạn văn viết "trừ khi người dùng đã tắt", nhưng máy đã tắt bằng bản cũ vẫn được bật lại một lần. Sửa trong `2ab8c92`: nêu rõ ngoại lệ và rằng tắt lại trong menu thì lựa chọn được nhớ.
2. **Khối cài không có bước sao lưu.** Khối cài xoá bản đang cài mà không giữ bản sao, trong khi cách quay lại của phase cần một bản `ditto`. Sửa trong `2ab8c92`: sao lưu `OSWidget.app` hoặc `What's up.app` (nếu có) vào một thư mục `mktemp -d` và in đường dẫn trước khi xoá. Đã chạy thử đoạn này trong bash và zsh với một thư mục giả có tên chứa dấu nháy đơn.

Ghi chú, không sửa: chạy một bản Debug từ derived data cũng làm đường dẫn bundle đổi, nên app sẽ chuyển mục đăng nhập sang bản đó; lần mở bản trong `/Applications` kế tiếp chuyển lại. Chỉ ảnh hưởng máy phát triển và tự hồi phục.

## Quyết định của supervisor

System Settings → Login Items là đích nghiệm thu. Trường `Name` của bản ghi BTM vẫn là "OSWidget" được chấp nhận, không sửa (`sfltool resetbtm` bị cấm). Tiêu chí thành công trong `plan.md` đã sửa chữ cho khớp trong commit đánh dấu xong `b8f469a`.

## Bằng chứng

- `scripts/acceptance-widget.sh preflight` với bản đã cài: exit 0 ("running OSWidgetWidget matches the installed file"); `/Applications/OSWidget.app` không còn, `/Applications/What's up.app` có.
- `bash -n` đạt cho `scripts/acceptance-widget.sh` và `scripts/acceptance-menu-bar.sh`.
- `swift test` trên main sau khi gộp: 377 test trong 36 suite, 0 lỗi (nhánh có 371; main thêm test của phase 5).
- `xcodegen generate` và `xcodebuild … -configuration Debug -allowProvisioningUpdates` vào derived data tạm trên main: BUILD SUCCEEDED; derived data đã xoá.

## Commit

- `2ab8c92` docs: sao lưu bản cài và ghi rõ trường hợp bật lại một lần (trên nhánh)
- `9c81f32` merge vào main
- `b8f469a` đánh dấu phase xong, sửa chữ tiêu chí BTM
- Worktree `/Users/onedayin20902/personal/os-widget-whats-up-app-name` và nhánh `feat/whats-up-app-name` đã xoá.
