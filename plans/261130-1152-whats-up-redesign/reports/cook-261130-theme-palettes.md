# Báo cáo: bảng màu theo khung giờ và lịch đổi màu

Kết quả: đã làm xong bước 1–5 của giai đoạn bảng màu trên nhánh `feat/theme-palettes` (worktree `/Users/onedayin20902/personal/os-widget-theme-palettes`). Toàn bộ test qua và app cùng widget đều build được.

## Commit

- `2acfdd5` feat(theme): add the five time-slot palettes, Aurora background and Peek drawing
- `6878dcd` feat(macos): publish the current palette through a theme clock
- Commit báo cáo này nằm ngay sau hai commit trên.

## API công khai (module `OSWidgetKit`)

- `PaletteColor`: màu sRGB lưu bằng số, có `init(hex:)`, `mixed(with:fraction:)` (giống `color-mix` của CSS) và `color`.
- `Palette`: enum gồm `mist`, `matcha`, `ocean`, `dusty`, `lavender`, có `displayName` (Sương sớm, Trà xanh, Biển lặng, Hoàng hôn dịu, Oải hương), `lightStops`, `darkStops`, `stops(dark:)` / `stops(for:)`, `ink(dark:)` / `ink(for:)` (`#1f2430` / `#eef0f4`) và `base(dark:)` (`#ffffff` / `#10131a`, nền mà demo trộn vào).
- `PaletteSchedule`: có `slotStartHours` = [5, 9, 13, 17, 20], `order(forDayOf:calendar:)`, `palette(at:calendar:)` và `nextChange(after:calendar:)`.
- `AuroraBackground(palette:)`: lưới `MeshGradient` 3×3, chọn stop sáng hoặc tối theo `colorScheme`.
- `PeekShape(pose:faceStyle:)`: có `Pose` (idle, new, unread, quiet, offline, attention) và `FaceStyle` (`.white`, `.gradient(Palette)`).

Phía app có `ThemeClock` (`@MainActor @Observable`, nằm ở `App/ThemeClock.swift`). Nó giữ `palette`, đặt một timer ở `nextChange` và refresh khi máy thức dậy (`NSWorkspace.didWakeNotification`), khi đổi giờ (`NSSystemClockDidChange`) hoặc khi đổi múi giờ. `AppEnvironment.themeClock` tạo đối tượng này và `AppDelegate` gọi `start()` khi khởi động. Các view ở giai đoạn sau đọc nó bằng `@Environment(ThemeClock.self)`, còn host thì inject bằng `.environment(env.themeClock)`.

## Cách hoạt động của lịch

- Mỗi ngày (theo lịch địa phương) xáo 5 bảng màu bằng Fisher–Yates với bộ sinh Park–Miller, seed = `yyyymmdd`. Phép tính chỉ dùng số nguyên, nên app và widget extension luôn ra cùng một thứ tự.
- Từ 00:00 đến 04:59 vẫn dùng bảng màu của khung 20–05 ngày hôm trước, nên màu không đổi lúc nửa đêm.
- `nextChange` dùng `Calendar.nextDate(... matchingPolicy: .nextTime)` cho từng giờ bắt đầu khung rồi lấy mốc sớm nhất, nên đúng cả khi qua nửa đêm và vào ngày đổi giờ mùa hè.

## Kiểm tra

- `swift test --filter PaletteScheduleTests`: 17 test trong 1 suite, đều qua. Trước khi có code, test đã được viết và chạy fail (lỗi biên dịch vì chưa có `Palette`).
- Các trường hợp được test: mỗi ngày dùng đủ 5 màu một lần (kiểm 60 ngày liền); cùng ngày cho cùng thứ tự; thứ tự đổi giữa các ngày; thứ tự theo ngày địa phương; biên 04:59/05:00, 19:59/20:00 và các biên giữa ngày; 00:30 giống 20:00 hôm trước, kể cả qua tháng và năm; `nextChange` qua nửa đêm; ngày đổi giờ ở America/New_York (8/3/2026 còn 3,5 giờ, 1/11/2026 còn 5,5 giờ); giá trị màu khớp demo.
- `swift test` toàn bộ: 256 test trong 23 suite đều qua (239 test cũ cộng 17 test mới).
- `xcodegen generate && xcodebuild ... build` (DerivedData nằm trong scratchpad): **BUILD SUCCEEDED** sau khi xoá DerivedData và build lại, cả app lẫn widget. Không có cảnh báo nào trong các file mới.
- Đã render Peek (6 tư thế, mặt trắng và mặt gradient) và Aurora (5 bảng màu ở cả chế độ sáng và tối) ra PNG bằng `ImageRenderer` để so với demo. Hình khớp demo.
- `git grep` tìm mã kế hoạch trong file mới và commit message: không có kết quả nào.

## Khác với file phase

- `AuroraBackground` ở chế độ widget không đủ màu (dimmed hoặc accented) vẽ `Color.clear`, để hệ thống hiện nền trơn của nó, thay vì tự tô một màu đặc. Lý do: ở các chế độ đó hệ thống tự nhuộm hoặc làm nhạt nội dung, nên một khối màu đặc sẽ thành mảng sáng che chữ.
- Bố cục lưới 3×3 là cách dựng lại 3 radial gradient của demo: stop 1 ở góc trên trái, stop 2 ở góc trên phải, stop 3 ở góc dưới phải, và ô giữa là stop 2 trộn 55% với nền.
- `PeekShape` không vẽ chấm badge chưa đọc. Chấm đó chỉ thuộc icon thanh menu, sẽ làm ở giai đoạn icon Peek.
- `Palette` có thêm `base(dark:)` vì demo trộn gradient vào nền này. `ThemeClock` có thêm việc theo dõi đổi múi giờ, vì đổi múi giờ cũng là một kiểu đổi giờ.
- Sửa thêm `AppEnvironment.swift` và `AppDelegate.swift`, chỉ vài dòng, để khởi động `ThemeClock`. Không đụng các file mà nhánh đổi tên đang sửa.

## Lưu ý

- Lần `xcodebuild` đầu tiên (chạy ngay sau `xcodegen generate`) báo BUILD FAILED nhưng không in dòng `error:` nào. Hai lần build sau, trong đó có một lần build sạch từ đầu, đều thành công. Có thể đây là lỗi thoáng qua lúc resolve package hoặc provisioning; tôi không tái hiện được.

## Câu hỏi còn mở

- Không có.
