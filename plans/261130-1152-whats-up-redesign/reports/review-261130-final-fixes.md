# Review: sửa chip thẻ mới nhất và cài lại extension widget

Kết luận: nhánh `fix/card-chips-and-widget-reinstall` đúng về hành vi. Review tìm ra hai lỗi nhỏ trong `scripts/acceptance-widget.sh`, đã sửa trên nhánh bằng hai commit riêng. Nhánh đã merge `--no-ff` vào main (ccb3d04); worktree và nhánh đã gỡ. Không có finding nào cần operator quyết định.

## Phạm vi

`git diff main...fix/card-chips-and-widget-reinstall` trên nền 0362f1c, gồm 8ff0092, 661c060, 1cc303c, 1971767. Đã đọc báo cáo debug, báo cáo cook và báo cáo nghiệm thu trên MacBook, cùng `ItemsWidgetView.swift`, `ItemRow.swift` và `ItemRowActions.swift` để đối chiếu lời nhắc của script.

## Finding và bản sửa

| # | Vị trí | Vấn đề | Sửa |
|---|---|---|---|
| 1 | `scripts/acceptance-widget.sh:58` | Khi `lsof` lỗi (pid vừa thoát giữa `pgrep` và `lsof`, hoặc không đọc được tiến trình), `set -euo pipefail` làm phép gán `running=$(…)` thoát script ngay. Khi chạy riêng `preflight`, script thoát mã 1 mà không in gì, nên thông báo "could not read the executable" không bao giờ hiện. Tái hiện bằng một pid giả: thoát mã 1 và không có dòng nào. | ed85a21: thêm `|| true` vào pipeline. Sau sửa: `FAIL preflight: could not read the executable of OSWidgetWidget pid 99999999`, mã 1. |
| 2 | `scripts/acceptance-widget.sh:400` | Lời nhắc của `offline` lồng `"Đã đọc"` trong chuỗi `"…"` mà không escape, nên in ra không có dấu ngoặc kép. `bash -n` vẫn qua. | 51d42fd: escape thành `\"Đã đọc\"`, giống các lời nhắc khác. |

## Kiểm tra từng thay đổi

**Căn chip (`ExpandedItemCard.swift`).** Harness SwiftPM ngoài repo (đã xoá, không commit) dùng một bản sao có gắn đo khung của `ExpandedItemCard`, render bằng `ImageRenderer` scale 2, rộng 394 pt như trong danh sách 410 pt. Có 16 biến thể: sáng và tối, nguồn ngắn ("cli") và dài, mới nhất và cũ hơn, đã đọc và chưa đọc. Tất cả PASS:

- Tâm của "Mới nhất" và của nút thu gọn trùng tâm chip "Thông báo" và vòng chữ cái đầu (lệch 0,0 pt).
- Đáy "Mới nhất" ở 34 pt và đáy nút thu gọn ở 38 pt, trong khi tiêu đề bắt đầu ở 46 pt. Tiêu đề hai dòng không bị cắt hay bị đè. Mép trái của chip góc (314,5 và 354 pt) nằm sau điểm cuối hàng chip (tối đa 285,5 pt).
- Xem ảnh render bằng mắt: chip góc nằm cùng hàng ở cả hai chế độ màu.

**`layoutPriority(1)` cho tuổi.** Nguồn không bị ẩn hẳn. Ở trường hợp chật nhất (nguồn dài, mục đã đọc nên có thêm chip "Đã đọc"), nguồn còn rộng 19,5 pt và hiện "a…", còn tuổi hiện đủ ("8 minutes"). Thẻ chỉ dùng trong danh sách có độ rộng cố định 410 pt (`ItemListView.swift:89`), nên không có trường hợp hẹp hơn. Việc ưu tiên tuổi hơn tên nguồn là lựa chọn đã ghi trong báo cáo cook.

**Bước cài trong `docs/setup-guide.md`.** `pkill -x OSWidgetWidget || true` khớp tên tiến trình thật (`pgrep -x OSWidgetWidget` trả pid 69847, chạy `/Applications/OSWidget.app/Contents/PlugIns/OSWidgetWidget.appex/Contents/MacOS/OSWidgetWidget`). Khi không có tiến trình, `pkill` trả mã 1 và `|| true` bỏ qua. Bước nằm sau `ditto` và trước `open`, đúng thứ tự. Không có tài liệu cài đặt nào khác cần cùng bước.

**Preflight của script.** `bash -n` qua. Dòng `txt` đầu tiên trong `lsof -Fi` đúng là binary chính (đã đối chiếu tên file bằng `-Fn`). Thử bằng một bản sao trong scratchpad, với `pgrep` giả và đường dẫn cài giả:

| Trường hợp | Kết quả |
|---|---|
| Không có tiến trình | Thông báo "no OSWidgetWidget process running", mã 0 |
| Hai tiến trình cùng khớp | PASS, mã 0 |
| Inode khác bản cài | `FAIL … runs an older binary … Run: pkill -x OSWidgetWidget …`, mã 1 |
| Pid không đọc được | Trước sửa: mã 1, im lặng. Sau sửa: thông báo rõ, mã 1 |
| Chưa cài app | `FAIL preflight: … is not installed`, mã 1 |

Chế độ `preflight` thoát trước mọi bước dùng token hay server. Script thật chạy một lần trên máy: `preflight: running OSWidgetWidget matches the installed file (inode 265018414)`, mã 0, không hỏi gì và không gọi server.

**Lời nhắc theo Aurora.** Khớp với widget: mục mới nhất là hero có pill "Đã đọc" (chỉ khi chưa đọc), "Xem chi tiết" và nút xoá (`ItemsWidgetView.swift` `HeroButtons`). Medium chỉ có hero, large có hero và 4 hàng. Dấu ✓ chỉ có ở hàng chưa đọc của large (`ItemRowActions.swift`). Trong `checklist`, "note" và "generic" không đứng đầu nên dùng ✓ trên hàng là đúng.

## Merge và kiểm tra sau merge

- Main có một bản untracked của `debug-261130-widget-buttons-and-chips.md` chặn merge. Bản này giống hệt bản trên nhánh (`git diff --no-index` không có khác biệt), nên đã xoá bản untracked để merge ghi lại đúng nội dung đó.
- Commit merge: ccb3d04 (`git merge --no-ff`).
- `swift test` trên main sau merge: 351 test, 31 suite đều qua.
- `xcodegen generate` và `xcodebuild` Debug với derived data tạm: BUILD SUCCEEDED. Derived data đã xoá, `xcodegen` không làm thay đổi file đã theo dõi.
- Worktree `/Users/onedayin20902/personal/os-widget-final-fixes` đã gỡ, nhánh đã xoá.

## Không đụng

Không đụng `/Applications/OSWidget.app`, tiến trình đang chạy, server, Keychain, App Group, plan.md hay các file phase. Không chạy tiêu chí nào publish lên server. Harness, script thử và derived data trong scratchpad đã xoá; phiên này không để lại tiến trình nào.

## Câu hỏi chưa giải quyết

- Bước `read` và phần checklist còn lại của nghiệm thu vẫn cần chạy lại trên bản đã cài; việc này nằm ngoài phạm vi review.
