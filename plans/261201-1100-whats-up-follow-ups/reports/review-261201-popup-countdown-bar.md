# Review: thanh đếm ngược của popup

Kết quả: nhánh `perf/popup-countdown-bar` đúng yêu cầu của phase. Có một phát hiện, đã sửa trên nhánh
(`9913077`): animation của layer chạy ở tần số tối đa của màn hình (120 Hz trên ProMotion), đây là nguyên
nhân thật của phần lớn mức tăng WindowServer mà cook ghi nhận. Đã merge vào main.

## Phạm vi

`git diff main...perf/popup-countdown-bar` tại `e37b20d`: `Popup/CountdownBarMotion.swift` (mới), 6 test
`CountdownBarMotionTests`, `CountdownBar` và `CountdownBarLayer` trong `App/Popup/PopupContentView.swift`,
báo cáo cook.

## Kiểm tra hành vi (harness ngoài repo, đã xoá)

Harness biên dịch nguyên văn `PopupCountdown`, `CountdownBarMotion`, `PopupCountdownModel`, `CountdownBar` và
`CountdownBarLayer` từ nhánh, đặt trong một `NSPanel` nonactivating với `NSHostingView` như popup thật, và điều
khiển bằng model. 16 trên 17 kiểm tra đạt:

- Không có countdown: scale 0, không animation. Countdown mới: animation từ ~1 về 0 trong ~30 s; sau 3 s lớp
  presentation ở 0,900.
- Năm lần vẽ lại popup không liên quan và một lần đổi kích thước: cùng animation (cùng `beginTime`), không giật.
- Bar theo kích thước view (360 → 240 pt, mép trái cố định).
- Tạm dừng: animation bị gỡ, bar đứng đúng tỷ lệ của model (0,8779), khớp với vị trí trên màn hình (0,8779), và
  đứng yên 1,5 s. Tiếp tục: chạy từ đúng tỷ lệ đó trong đúng thời gian còn lại.
- Màu theo tint sáng/tối với alpha 0,55; đổi màu không khởi động lại bar đang đứng.
- Hết giờ: bar về 0. Kiểm tra "animation đã bị gỡ" không đạt trong harness vì animation đã xong vẫn gắn trên
  layer đến lần commit sau; không ảnh hưởng app vì controller đóng popup đúng lúc hết giờ và `hidden` gỡ nó.
- Reduce Motion: bar cũ (`TimelineView(.animation)`) không xét Reduce Motion, bar mới cũng không; hành vi giữ
  nguyên. Màu palette: bar dùng mực (`Palette.ink`) theo chế độ sáng/tối, không theo palette, như bản cũ.

## Phát hiện

1. **Animation không giới hạn tần số khung hình** (`App/Popup/PopupContentView.swift:158`, đã sửa ở `9913077`).
   `CABasicAnimation` mặc định chạy ở tần số tối đa của màn hình; máy này là Liquid Retina XDR (ProMotion,
   120 Hz), nên render server ghép lại popup 120 lần mỗi giây suốt 30 s, trong khi bar chỉ đi khoảng 11 pt mỗi
   giây (340 pt trong 30 s). Sửa: `preferredFrameRateRange` 15–30, ưu tiên 30 (khoảng 0,4 pt mỗi khung, vẫn
   mượt). Đo WindowServer bằng harness (trung bình giây 5–30, `top -s 1`), xen kẽ các chế độ:

   | Cặp | Tĩnh | Không giới hạn | Giới hạn 30 |
   |-----|------|----------------|-------------|
   | 1 | 28,48 | 44,39 | 30,77 |
   | 2 | 35,46 | 40,62 | 31,57 |
   | 3 | 13,96 | | 22,17 |
   | 4 | 5,59 | | 16,25 |
   | 5 | 27,42 | | 23,61 |

   Không giới hạn cao hơn tĩnh trung bình 10,5 điểm (2 cặp); giới hạn 30 cao hơn tĩnh trung bình 2,7 điểm
   (5 cặp, dao động −3,8 đến +10,7). Kết luận: mức tăng WindowServer là thật và chủ yếu do tần số 120 Hz; phần
   còn lại nằm trong độ nhiễu (WindowServer dao động 5–35 % khi không có gì chạy). Phase 7 đo lại trên bản
   Release cuối cùng theo quy trình của phase.

Không tìm thấy animation chạy mãi hay layer vẽ lại liên tục: layer chỉ có `backgroundColor` (không có
contents, không `draw`), animation có `duration` hữu hạn, và `apply` chỉ thêm animation khi motion đổi.

## Kiểm tra trên main sau merge

- `swift test`: 372 test trong 35 suite đạt (nhánh: 357 trong 32).
- `xcodegen generate` và `xcodebuild` Debug với derived data tạm, trên main gồm cả bản đổi tên đã merge sau
  (`0229025`): BUILD SUCCEEDED; derived data đã xoá.
- Merge `4575b81`, đánh dấu xong `66db980`. Worktree và nhánh đã gỡ.

## Câu hỏi còn mở

1. Kiểm tra bằng mắt (giữ khi con trỏ ở trong, chạy tiếp khi ra) vẫn để cho phase 7, như báo cáo cook.
