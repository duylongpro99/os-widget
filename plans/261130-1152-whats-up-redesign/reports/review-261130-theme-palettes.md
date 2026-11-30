# Review: bảng màu theo khung giờ và lịch đổi màu

Kết quả: nhánh `feat/theme-palettes` đã được review, sửa hai lỗi ngay trên nhánh rồi merge vào `main` bằng `--no-ff` (merge commit `d1443e7`). Test và build sạch đều qua. Worktree và nhánh đã xoá.

## Phát hiện và cách sửa

1. **Xáo trộn hằng ngày gần như không xáo** (nghiêm trọng, đã sửa ở `b9b6c36`).
   `PaletteSchedule.swift` (hàm `shuffled`) dùng Park–Miller với seed `yyyymmdd`. Hai ngày liền nhau có seed chênh 1, nên lần rút đầu tiên chỉ lệch 16807/2³¹ và gần như luôn cho cùng chỉ số. Đo trên năm 2026: khung 20–05 giữ **cùng một bảng màu ở 364/364 cặp ngày liền kề**, và cả năm chỉ có 24 thứ tự khác nhau. Điều này trái với quyết định "order shuffled each day".
   Cách sửa: thay bộ sinh bằng SplitMix64 (vẫn chỉ dùng số nguyên, không `hashValue`, không random hệ thống). Sau khi sửa, mỗi khung trùng bảng màu hôm trước khoảng 67–74/364 ngày (kỳ vọng khoảng 1/5) và có 116 thứ tự khác nhau trong năm.
   Thêm 2 test: `orderIsFixedForAKnownDay` chốt thứ tự của 30/11/2026 và 1/1/2027, và `consecutiveDaysDoNotRepeatTheSameSlotPalette` kiểm mỗi khung lặp dưới 120/364 ngày cùng ít nhất 60 thứ tự khác nhau. Cả hai test fail trên code cũ và pass trên code mới.
   Ghi chú: báo cáo cook vẫn ghi "Park–Miller". Báo cáo đó là bản ghi lịch sử nên tôi không sửa; code hiện tại dùng SplitMix64.

2. **`ThemeClock` không gỡ timer và observer** (nhẹ, đã sửa ở `9aed8c1`).
   `App/ThemeClock.swift` không có `deinit`. Hiện tại đối tượng sống suốt vòng đời app nên chưa gây lỗi, nhưng brief yêu cầu gỡ khi huỷ. Đã thêm `isolated deinit` (dự án nhắm macOS 26, compiler Swift 6.4) để invalidate timer và gỡ các observer trên đúng main actor. App build qua.

## Các điểm đã kiểm và đạt

- Màu: cả 5 bảng màu, 3 stop sáng và 3 stop tối, khớp chính xác với các rule `.pal-*` trong `design-261130-1830-whats-up-aurora-detail-demo.html`. Ink `#1f2430`/`#eef0f4` và base `#ffffff`/`#10131a` cũng khớp. Ô giữa của lưới bằng `color-mix(a2 55%, base)`, đúng với nền widget trong demo.
- Quy tắc 00:00–05:00 dùng khung 20–05 của ngày hôm trước, đúng cả khi qua tháng và năm.
- `nextChange` dùng `Calendar.nextDate(..., .nextTime)` cho từng giờ bắt đầu khung, nên đúng khi qua nửa đêm và vào ngày đổi giờ mùa hè (có test cho America/New_York).
- `ThemeClock`: `@MainActor @Observable`. Timer và observer gọi lại bằng `MainActor.assumeIsolated` trên main run loop và queue `.main`, nên đúng về isolation. `start()` gọi lần hai sẽ không làm gì.
- `AuroraBackground` dùng `MeshGradient` 3×3.
- Các sai lệch của cook mà supervisor đã chấp nhận (`Color.clear` ở chế độ không đủ màu, `Palette.base`, theo dõi đổi múi giờ, `PeekShape` không có chấm badge, sửa nhỏ ở AppEnvironment/AppDelegate) đều không có lỗi cụ thể. Ở chế độ dimmed/accented hệ thống tự vẽ nền theo appearance, còn `Palette.ink(for:)` chọn màu chữ theo `colorScheme`, nên chữ vẫn đọc được. Giai đoạn widget cần dùng `ink(for:)` thay vì một màu cố định.
- API phục vụ được các giai đoạn 3–7: popup, list và window đọc `ThemeClock` từ environment. Timeline widget lấy bảng màu theo ngày của entry qua `palette(at:)` và `nextChange`. `PeekShape` dùng cho popup, list và widget; icon thanh menu có renderer riêng.

## Mutation check

- Đổi giờ bắt đầu khung 20 thành 19: `nextChangeIsTheNextSlotStart` fail. Đã hoàn lại.
- Đổi seed (+1 ngày): trên code gốc **không test nào fail**. Đây là lý do thêm test chốt thứ tự. Trên code đã sửa, `orderIsFixedForAKnownDay` fail. Đã hoàn lại.

## Kiểm tra

- `swift test` trên nhánh: 258 test trong 23 suite, tất cả qua (256 cũ cộng 2 test mới).
- `swift test` trên `main` sau merge: 258 test, tất cả qua.
- Sau merge, trên `main`: `xcodegen generate && xcodebuild ... -derivedDataPath <thư mục mới>` cho **BUILD SUCCEEDED** ngay lần đầu, cả app lẫn `OSWidgetWidget.appex`. Không tái hiện được lỗi "BUILD FAILED không có dòng error" mà cook gặp. DerivedData tạm đã xoá.
- `git log --format=%B main..feat/theme-palettes` và các file mới không chứa mã plan, phase hay quyết định.

## Commit

- `b9b6c36` fix(theme): shuffle each day's palettes with SplitMix64
- `9aed8c1` fix(macos): stop the theme clock's timer and observers when it goes away
- `d1443e7` merge: add the time-slot palettes, Aurora background and theme clock

## Câu hỏi còn mở

- Không có.
