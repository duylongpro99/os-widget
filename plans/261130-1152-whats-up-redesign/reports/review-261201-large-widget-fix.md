# Review: sửa widget What's up cỡ lớn trống

Ngày 2026-12-01. Review nhánh `fix/large-widget-blank` (00812a0, 55d049d, e161651, gốc main `1ebe4f3`), sửa thêm hai
lỗi nhỏ trên nhánh, rồi merge vào main bằng `--no-ff` ở `f03bb55`. Worktree và nhánh đã xoá.

## Kết luận

Bản sửa đúng và đủ. Khung 62 pt chứa được mọi chuỗi tuổi mà `WidgetAge.format` có thể sinh ra, ở cả tiếng Anh lẫn
tiếng Việt. Tiêu đề hàng vẫn bị cắt gọn gàng, ✓ và 🗑 vẫn hiện, ở cả chế độ sáng lẫn tối. Tiêu chí `large-draw` PASS
trên bản đã cài. Không có phát hiện nào cần người vận hành quyết.

## Độ rộng chữ tuổi

Đo bằng harness offscreen ngoài repo (đã xoá), cỡ chữ hệ thống 11 pt, với mọi đơn vị và các giá trị 1, 9, 10 và giá
trị lớn nhất của đơn vị đó (59 giây, 59 phút, 23 giờ, 30 ngày, 11 tháng, 99 năm). Mỗi chuỗi đo hai cách:
`NSAttributedString.size` và `ImageRenderer` của `Text(...).fixedSize()`.

| Locale | Chuỗi dài nhất | Độ rộng |
|---|---|---|
| `en_US`, `en_VN` (máy này) | "59 seconds" | 61,17 pt (ImageRenderer làm tròn 62) |
| `vi_VN` | "10 tháng" | 45,30 pt |

Các chuỗi tiếng Anh lớn tiếp theo: "10 seconds" 59,40, "59 minutes" 58,63, "10 months" 54,42, "23 hours" 46,37. 30
ngày được định dạng thành "1 month", nên không có chuỗi ngày hai chữ số dài hơn. 62 pt vừa, dư 0,83 pt. Biên này mỏng
nhưng đủ: nếu sau này đổi font hay cỡ chữ của hàng thì phải đo lại, và lúc đó `lineLimit(1)` chỉ cắt chữ tuổi chứ
không làm hỏng bố cục. Không đổi giá trị.

## Render hàng của widget lớn

Harness host `ItemsWidgetContent` thật (có `Link` thật) trong `NSHostingView` 344×344, nền Mist, bốn hàng có tiêu đề
dài, tuổi "58 seconds", "59 minutes", "23 hours", "10 months" (một hàng đã đọc). Render bốn lần: sáng và tối, mỗi chế
độ ở `en_VN` và `vi_VN`.

- Tiêu đề cắt bằng "…" và còn đọc được 15–20 ký tự đầu ("Một tiêu đề rất…", "serendipity is a v…").
- Loại và tuổi nằm liền nhau, không bị cắt.
- ✓ hiện ở ba hàng chưa đọc, 🗑 ở cả bốn hàng, không chồng lên chữ.
- Chữ đọc rõ trên nền ở cả sáng lẫn tối.

Ảnh nằm trong scratchpad của phiên và đã xoá cùng harness.

## Tiêu chí `large-draw`

- Tìm đúng cửa sổ: chỉ cửa sổ 360×360 của NotificationCenter có chữ "What's up" hoặc tên widget. Widget vocab không có
  cỡ lớn, widget items cỡ vừa không phải 360×360, nên không nhầm.
- Không đọc token, không gọi server, không hỏi gì; nhánh `large-draw` thoát trước mọi bước cần token.
- `bash -n` đạt.
- Chạy trên bản đã cài: PASS (1 cửa sổ, chữ "What's up" được vẽ, 16 nút rộng hơn 0, 0 dòng NaN, không crash report mới
  từ 09:59:57). Với mốc `2026-12-01 09:40:00` nó FAIL, mã thoát 1, và nêu đúng `NotificationCenter-2026-12-01-094756.ips`.

## Phát hiện và sửa

| # | Phát hiện | Sửa |
|---|---|---|
| 1 | `scripts/acceptance-widget.sh:669` (nay đã sửa): câu 5 của `checklist` hỏi "chạm thân hàng không làm gì?", trong khi thân hàng là `Link` tới `whatsup://item/<id>` (`apps/macos/Widget/ItemRow.swift:13`), và `MenuBarController.showList(focus:)` mở danh sách, cuộn tới mục, mở rộng nó, nháy viền và đánh dấu đã đọc. | `8b7e3ef`: câu hỏi mới khớp đúng hành vi này. |
| 2 | `check_large_draw`: SINCE sai định dạng làm cả `log show` lẫn `find -newermt` lỗi trong im lặng, nên tiêu chí **PASS** (đã tái hiện với `large-draw "not a date"`). | `6d5cf3a`: kiểm SINCE theo `YYYY-MM-DD HH:MM:SS`, FAIL khi đọc log NotificationCenter thất bại. |
| 3 | Cùng hàm: dưới `set -e`, nếu trình đọc AX dừng bất thường thì script thoát không in dòng FAIL và để lại thư mục tạm. | `6d5cf3a`: in FAIL kèm lý do và xoá thư mục tạm. |
| 4 | Cùng hàm: cửa sổ trống có thể giữ tiêu đề cũ "OS Widget" (theo báo cáo debug), không khớp "OSWidget", nên lý do FAIL thành "không có cửa sổ" thay vì "không vẽ". | `6d5cf3a`: khớp cả "OS Widget". |

Sau khi sửa: `bash -n` đạt; `large-draw` PASS (mã 0), SINCE sai FAIL (mã 1), mốc 09:40 FAIL (mã 1).

## Merge và kiểm tra

- Merge: `f03bb55` (`merge: give the large widget's row age a fixed width so it draws`).
- `git diff 00812a0 main -- apps/` rỗng, nên không cài lại. Bản đang cài vẫn là bản Release dựng từ `00812a0`.
- `swift test` trên main: 351 test, 31 suite đều qua.
- `xcodegen generate && xcodebuild ... -configuration Debug ... build` với derived data tạm: `BUILD SUCCEEDED`; derived
  data đã xoá. `pluginkit` vẫn chỉ có một plug-in trong `/Applications`.
- Cuối phiên: `large-draw` PASS, `preflight` khớp inode 265696885, một `OSWidget` (55500), một `OSWidgetWidget` (90737).
- Worktree `/Users/onedayin20902/personal/os-widget-large-widget-fix` đã xoá bằng `git worktree remove --force` (kèm
  `target/`, `.build/` và project Xcode sinh ra); nhánh `fix/large-widget-blank` đã xoá.

## Câu hỏi chưa giải quyết

Không có.
