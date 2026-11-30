# Báo cáo: widget Aurora và widget từ vựng

Nhánh `feat/aurora-widgets`, worktree `../os-widget-aurora-widgets`, tách từ main `a6df47d`. Chưa merge, chưa push.

## Kết quả

- Widget các mục nay vẽ trên nền `AuroraBackground` của bảng màu đang chạy, có ba cỡ:
  - Nhỏ: tiêu đề "What's up", số tin chưa đọc (46pt, chữ tròn), "tin mới đang chờ", tiêu đề tin mới nhất (tối đa 2 dòng, rộng 96pt) và Peek 92pt nhô lên ở mép dưới bên phải.
  - Vừa: phần đầu gồm Peek, "What's up" và viên "N mới"; tin mới nhất hiện cỡ lớn (nguồn · thời gian, tiêu đề 21pt, một dòng chi tiết); các nút "Đã đọc" (dùng intent đọc), "Xem chi tiết" và nút xoá (dùng intent xoá).
  - Lớn: giống cỡ vừa nhưng tiêu đề được 2 dòng, thêm 4 hàng mờ bên dưới. Mỗi hàng có chấm chưa đọc, tiêu đề, "loại · thời gian" và hai nút đọc, xoá (`ItemRowActions`).
- Widget mới "Từ của giờ này" (cỡ nhỏ và vừa) hiện từ, IPA, từ loại và nghĩa đầu tiên của mục vocab mới nhất.
- `WidgetSnapshot.latestVocab` (tuỳ chọn) giữ mục vocab mới nhất còn hiển thị và giải mã được, kể cả đã đọc, kể cả khi nó không nằm trong 6 mục mới nhất. Snapshot cũ không có trường này giải mã ra `nil`.
- `WidgetTimeline.entries` (file mới trong OSWidgetKit/Widget) tạo các mốc: bây giờ, mỗi lần một mục hết hạn trước lần đổi màu kế tiếp, và lúc đổi màu (`PaletteSchedule.nextChange`). Snapshot và bảng màu của mỗi mốc tính theo ngày giờ của mốc đó. Policy là `.atEnd`, nên mỗi khung giờ chạy đúng một timeline (5 lần/ngày) và app không phải reload. Khi chưa đọc được store, `paletteDates` vẫn tạo hai mốc để thông báo cũng đổi màu theo khung giờ.
- Chế độ dimmed/accented: `AuroraBackground` đã vẽ nền trong suốt. Chữ dùng `Palette.ink`, ở hai chế độ này thì chuyển sang màu primary của hệ thống. `widgetAccentable` gắn trên số đếm, viên "N mới", chấm chưa đọc và Peek.
- Trạng thái rỗng và chưa đồng bộ giữ thông báo "Chưa có mục" / "Mở What's up để đồng bộ"; widget từ vựng có thêm "Chưa có từ nào". Peek đổi tư thế: unread khi có tin chưa đọc, idle khi đã đọc hết, quiet khi trống, offline khi không đọc được store.
- `WidgetReloader` reload mọi kind trong `WidgetKind.all` (items và vocab). Mỗi yêu cầu vẫn ghi một dòng log như trước.

## Kiểm tra

- `swift test`: 269 test trong 24 suite, tất cả đều qua (trước đây 258; thêm 11 test).
- `swift test --filter WidgetSnapshotTests`: 20 test trong 2 suite đều qua. Suite timeline nằm lồng trong `WidgetSnapshotTests` nên filter bắt được cả hai suite.
- Viết test trước. Lần chạy đầu không biên dịch được vì chưa có `latestVocab` và `WidgetTimeline`.
- Có test giải mã snapshot ở định dạng hôm nay (JSON viết tay, không có `latestVocab`) và ra `nil`.
- `xcodegen generate` rồi `xcodebuild ... -configuration Debug build`: BUILD SUCCEEDED cho cả app và widget.
- Có Xcode preview cho mọi cỡ, mỗi cỡ bốn trạng thái: có tin, đã đọc hết, trống, chưa đồng bộ. Đã render PNG ngoài repo (thư mục scratch) bằng `ImageRenderer` ở cả sáng lẫn tối và so với demo: bố cục, cỡ chữ, viên, hàng mờ đều khớp, chữ đọc rõ.
- `scripts/widget-reload-count.sh --input scripts/testdata/widget-log-sample.ndjson` chạy được và ra đúng kết quả mong đợi ghi trong script. Log 24h thật trên máy này là của bản app cũ đang cài, nên không dùng để đánh giá nhánh này.
- Không chạy bản debug nào; không cài đè `/Applications/OSWidget.app`.

## Để lại cho lượt kiểm tra cuối trên MacBook

- Thêm từng widget lên desktop và xem ở sáng, tối, dimmed và accented (render ngoài widget không đặt được `widgetRenderingMode`).
- Tới mốc giờ thì màu đổi mà không cần mở app.
- Chạy `scripts/widget-reload-count.sh` với bản đã cài: số yêu cầu từ app không tăng do đổi màu; số timeline tăng khoảng 5 lần/ngày cho mỗi widget.

## Khác với file phase

- Có thêm nút xoá (biểu tượng thùng rác) ở cuối hàng nút của tin mới nhất, và nút đọc/xoá ở cuối mỗi hàng mờ. Demo không có các nút này, nhưng brief yêu cầu giữ intent đọc và xoá, và phase sau cũng ghi "read and delete buttons stay intents".
- "Xem chi tiết" tạm thời chỉ là nhãn: bấm vào thì mở app như mọi chỗ khác trên widget. `Link`/`widgetURL` thuộc phase deep link.
- Thêm cỡ `.small` vào `WidgetSize` (rowLimit 1) và giữ nguyên rowLimit của cỡ vừa (3) và lớn (6), vì `CompactCardTests` (không thuộc phạm vi được sửa) kiểm tra hai số này. View tự cắt còn 1 hoặc 5 mục.
- Tách view thành `ItemsWidgetView`/`VocabWidgetView` (đọc `widgetFamily`) và `…Content` (nhận `WidgetSize`), để render được mọi cỡ ngoài WidgetKit.
- Thời gian tương đối vẫn dùng `Text(_, style: .relative)` như trước, nên hiện dạng "5 phút, 0 giây" chứ không gọn như "43 phút" trong demo. Đã thử định dạng `.reference`, nhưng nó hiện ngược ("trong 5 phút") nên bỏ.
- Widget cấu hình `.contentMarginsDisabled()` và tự đệm 14pt như demo, để Peek ở cỡ nhỏ chạm được mép dưới.

## Câu hỏi còn mở

- Có muốn thời gian tương đối gọn hơn (chỉ một đơn vị) không? Nếu muốn thì cần một cách hiển thị tự cập nhật khác; có thể làm ở phase deep link hoặc phase hoàn thiện.
