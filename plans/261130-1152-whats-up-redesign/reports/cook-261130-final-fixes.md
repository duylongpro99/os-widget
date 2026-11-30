# Cook: sửa hai lỗi của lượt nghiệm thu cuối

Kết luận: cả hai lỗi đã sửa trên nhánh `fix/card-chips-and-widget-reinstall`. Chip "Mới nhất" và nút thu gọn nay cùng tâm với hàng chip (lệch 0 pt, trước đó 4 pt). Các bước cài đặt dừng extension widget cũ, và script nghiệm thu có preflight phát hiện extension chạy binary cũ. Chưa merge, chưa cài lại app.

## Thay đổi

| File | Thay đổi |
|---|---|
| `apps/macos/App/MenuBar/ExpandedItemCard.swift` | "Mới nhất" có khung cao 26 pt, lề trên 12, lề phải 14 (khớp hàng nguồn). Nút thu gọn (26 pt) dùng cùng lề, vốn lệch 2 pt. Tuổi của mục (`Text(ageSince:)`) có `layoutPriority(1)`. |
| `docs/setup-guide.md` (mục 1) | Thêm `pkill -x OSWidgetWidget || true` sau `ditto` và trước `open`, kèm một câu giải thích lý do. |
| `scripts/acceptance-widget.sh` | Lời nhắc theo bố cục Aurora; thêm `preflight_widget_extension`, chạy đầu mọi tiêu chí cần server và chạy riêng bằng `preflight`. |
| `plans/.../debug-261130-widget-buttons-and-chips.md` | Báo cáo debug, commit cùng bản sửa. |

## Đo bằng render

Harness SwiftPM ngoài repo (đã xoá), `ImageRenderer` scale 2, rộng 394 pt, mục chưa đọc, nguồn ngắn ("cli") và dài. So chữ cái đầu của "Thông báo" (T) với "Mới nhất" (M):

| Biến thể | Trước | Sau |
|---|---|---|
| Sáng, nguồn ngắn | M cao hơn 4.0 pt | 0.0 pt |
| Sáng, nguồn dài | 4.0 pt | 0.0 pt |
| Tối, nguồn ngắn | 4.0 pt | 0.0 pt |
| Tối, nguồn dài | 4.0 pt | 0.0 pt |

Nút thu gọn không render riêng; nó căn giữa theo cùng phép tính hình học (lề trên 12 + nửa chiều cao 26 = 25 pt, bằng tâm vòng chữ cái đầu).

## Tuổi bị cắt với nguồn dài

Tái hiện được: mục đã đọc, nguồn dài, thấy "acce… 8 mi…". Một dòng `layoutPriority(1)` trên tuổi giữ nguyên "8 minutes", và nguồn bị cắt thay vào đó ("a…" khi hàng đầy chip). Tôi chọn sửa vì đúng một dòng trong cùng view, và tuổi mang nhiều thông tin hơn tên nguồn. Nếu muốn ngược lại, bỏ dòng đó.

## Script nghiệm thu

- Lời nhắc `read`, `delete`, `offline`, `checklist` nay nói bấm pill "Đã đọc" trên mục lớn ở đầu widget; ✓ chỉ có ở hàng của widget large (mục checklist 3 và 4 dùng ✓ vì mục đó không đứng đầu).
- Bỏ "3 rows/6 rows" và "no check mark"; mô tả mới: medium chỉ có mục lớn, large có mục lớn và bốn hàng.
- Preflight so inode của dòng `txt` đầu tiên (`lsof -a -p <pid> -d txt -Fi`) với `stat -f %i` của `OSWidgetWidget` trong `/Applications/OSWidget.app/Contents/PlugIns/`. Không có tiến trình thì cho qua kèm ghi chú.
- Kết quả trên máy này: PASS (inode 265018414 khớp). Nhánh FAIL kiểm bằng bản sao script trỏ tới file khác: thoát mã 1 kèm thông báo hướng dẫn `pkill`.

## Kiểm tra

- `swift test`: 351 test, 31 suite đều qua.
- `xcodegen generate` và `xcodebuild` Debug (derived data tạm, đã xoá): BUILD SUCCEEDED.
- `bash -n scripts/acceptance-widget.sh`: đạt.
- Không đụng `/Applications/OSWidget.app`, server, Keychain, App Group; không có tiến trình nào do phiên này để lại.

## Câu hỏi chưa giải quyết

- Ai dừng extension cũ lúc 21:23 vẫn chưa rõ (nêu trong báo cáo debug); bước `pkill` mới biến việc đó thành một phần của quy trình cài.
- Bước `read` của acceptance vẫn cần chạy lại sau khi cài bản mới, ngoài phạm vi phiên này.
