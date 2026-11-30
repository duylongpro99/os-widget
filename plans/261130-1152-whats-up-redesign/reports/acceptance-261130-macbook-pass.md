# Báo cáo nghiệm thu trên MacBook: What's up redesign

Kết luận: bản Release dựng từ main (6723826) đã cài đè và chạy, nhưng lượt nghiệm thu chưa hoàn tất. Phần cài đặt, phần đo bằng script và một phần checklist đạt; nút đọc trên widget chưa kiểm được, hai lỗi hiển thị cần xem, và phần lớn checklist chưa chạy vì người vận hành dừng việc hỏi đáp ("Tự kiểm tra đi").

## Bản dựng và cài đặt

- SHA dựng: `6723826` (main). `swift test`: 351 test, 31 suite đều qua; `git status` không có thay đổi trong file đã theo dõi.
- Bản cũ trước khi cài: `CFBundleName` = `OSWidget`, phiên bản 0.1 (build 1). Đã sao lưu bằng `ditto` vào `/private/tmp/claude-501/-Users-onedayin20902-personal-os-widget/16a9ac8b-9c3d-4ea4-9336-1f5b066daa56/scratchpad/backup/OSWidget.app`. Thư mục này có thể bị dọn khi khởi động lại máy.
- Cài đúng như setup guide: `xcodegen generate`, `xcodebuild` Release với derived data tạm, thoát app, `rm -rf` rồi `ditto` vào `/Applications/OSWidget.app`, mở app, xoá derived data.
- Sau cài: `CFBundleName` và `CFBundleDisplayName` = "What's up", bundle id `local.oswidget.app`; `codesign --verify` đạt; entitlement có `app-sandbox`, `network.client`, `application-groups`; `pluginkit` liệt kê đúng một plug-in. App đồng bộ ngay không cần nhập lại token (Keychain và dữ liệu App Group giữ nguyên).
- Rollback: `osascript -e 'quit app "OSWidget"'; rm -rf /Applications/OSWidget.app; ditto <thư mục backup>/OSWidget.app /Applications/OSWidget.app; open /Applications/OSWidget.app`.

## Script nghiệm thu

| Script | Kết quả |
|---|---|
| `widget-reload-count.sh --last 2h` | PASS: 3 yêu cầu reload, khoảng cách tối thiểu lớn, 100% có timeline trong 5 giây. |
| `acceptance-widget.sh` tiêu chí 2 (item lên đầu widget) | Phần đo thời gian PASS: độ trễ xấu nhất mỗi vòng 179, 310, 289, 236, 199 ms trên medium và large. Câu hỏi nhìn bằng mắt cuối tiêu chí chưa trả lời. |
| `acceptance-widget.sh` tiêu chí `read` | FAIL, chạy 3 lần: không có dòng `widget.intent`. Lần 1 và 2 người vận hành bấm trong danh sách của app (log xác nhận), không phải trên widget. Lần 3 người vận hành nói "không có nút đọc nào hết" trên widget desktop, rồi không thấy mục. Sau lần bấm không có timeline mới nào. |
| `acceptance-widget.sh` `delete`, `reload`, `offline`, `checklist`, `day` | Chưa chạy (chặn bởi lỗi trên). |
| `acceptance-menu-bar.sh` | Chưa chạy: script đọc trả lời từ `/dev/tty`, phiên này không có tty. |

Không sửa script nào (không có lỗi do tên cũ hay icon cũ). Lời nhắc của script `read` vẫn ghi "check mark", đã cũ sau Aurora (mục nổi bật dùng nút "Đã đọc"); đề xuất cập nhật ở lượt khác.

## Checklist với người vận hành

| Mục | Kết quả | Lời người vận hành / bằng chứng |
|---|---|---|
| Peek "new": publish một mục, sóng 3 lần rồi yên | PASS | "3 lần rồi yên" |
| Popup chào: lời mở đầu, thanh đếm ngược, không lấy focus | PASS | "Đủ cả ba" |
| Thanh đếm ngược dừng khi hover | PASS | "Dừng khi hover" |
| Danh sách: mục mới nhất mở sẵn, còn chưa đọc | PASS | "Mở sẵn, vẫn chưa đọc" |
| Danh sách: mục dài bị cắt kèm "Xem tiếp trong cửa sổ lớn" | PASS | "Có, đúng" |
| Mở rộng một dòng cũ thì đánh dấu đã đọc, badge giảm | PASS | "Đọc, badge giảm" |
| Chấm hàng đầu của thẻ mục mới nhất ("Thông báo", "đã đọc", "mới nhất") | FAIL | "các button 'Thông báo' 'đã đọc' 'mới nhất' đang không aligned trên 1 dòng" |
| Nút đọc trên widget desktop | FAIL (chưa kiểm được) | "không có nút đọc nào hết"; script `read` không thấy `widget.intent` |
| Deep link `whatsup://item/unknown` chỉ mở danh sách | PASS (tự kiểm) | Log: `list.shown active=true`, không có lỗi |
| CPU sau khi đổi trạng thái | PASS có ghi chú (tự đo) | `top`: 51, 31, 16, 13 trong lúc popup mở, rồi 0.0, 6.4, 1.9, 2.6 khi đã yên |
| Một tiến trình app duy nhất | PASS (tự kiểm) | `pgrep`: một `OSWidget` |

Chưa kiểm: quiet mode, offline, attention, idle blink, Reduce Motion, sáng/tối, đổi bảng màu theo mốc giờ, lời mở đầu theo từng loại, các thao tác đọc/chưa đọc ở widget, cửa sổ lớn (mở ba nơi, ↑/↓, Esc, nhớ khung, căn giữa, xoá mục), widget items và vocab ở mọi cỡ và chế độ, nút xoá trên widget, chạm hero/dòng/vocab. Lý do: người vận hành dừng hỏi đáp sau lượt đầu. Ngoài ra widget desktop bị cửa sổ Ghostty phủ nên khó thấy khi kiểm.

## Các mục theo dõi thêm

| Mục | Kết luận |
|---|---|
| Tên trong Login Items | Hiển thị `OSWidget` (theo `sfltool dumpbtm`, Name = `OSWidget`, theo tên file `OSWidget.app`). Chưa xác nhận trong System Settings. |
| CPU thanh đếm ngược popup | Phần đo CPU khi popup đang mở cao hơn 30% ở giây đầu; chưa tách riêng được nên chưa có kết luận. |
| Tư thế Peek của widget vocab | Chưa kiểm. |
| Peek offline có badge bị cắt đầu phải cung | Chưa kiểm. |
| Thời gian tương đối theo locale hệ thống | Chưa kiểm. |
| Mục mới nhất cũ tự thu gọn khi có mục mới | Chưa kiểm. |

## Trạng thái cuối

Mục thử đã xoá khỏi server (không còn mục nguồn `acceptance-*`). Không còn tiến trình `top`, script hay `log stream` của phiên này. Chế độ yên lặng, mạng và token chưa bị đổi. Không in token nào.

## Câu hỏi chưa giải quyết

- Widget items có nút "Đã đọc" hoạt động khi chạm trên máy thật không, hay widget đang bị che hoặc chưa dựng lại?
- Có cần một lượt nghiệm thu thứ hai để chạy nốt các mục chưa kiểm không?
