# Brainstorm: nhắc nhở tự tạo trên máy (local reminders)

Ngày: 2026-12-01. Ticket: [docs/tickets/local-cron.md](../../docs/tickets/local-cron.md).

## Quyết định của người dùng

- Lịch có hai loại: **khoảng thời gian dùng máy** (ví dụ mỗi 20 phút dùng máy) và **giờ cố định trong ngày** (ví dụ 14:00 các ngày trong tuần). Không dùng cú pháp cron.
- Khi nhắc tới giờ: hiện **popup như bình thường + một hàng duy nhất cho mỗi nhắc nhở** trong danh sách và widget, được làm mới mỗi lần nhắc.

## Hiện trạng (đã đọc mã)

- Mọi mục đều đến từ server. `ItemStore.replaceAll` (đối chiếu đầy đủ mỗi 6 giờ) bỏ mọi mục không có trong `GET /items`, nên một mục chỉ có ở máy sẽ bị xoá nếu không xử lý riêng.
- `markRead`, `delete` và `drain` (hộp thư của widget) đều xếp thao tác vào hàng đợi gửi lên server. Mục cục bộ gửi lên sẽ nhận 404 và bị bỏ, vô hại nhưng tốn request trong bucket 20 request.
- App chỉ có token client, không publish được. Popup đi qua `ItemStore.announce` và `PopupPolicy` (tôn trọng chế độ yên lặng, cài đặt theo `kind`, danh sách đang mở).
- Thẻ `notification` đã có view ở popup, danh sách và widget.

## Contract

**Outcome.** Người dùng tạo, sửa, bật/tắt và xoá nhắc nhở trong cửa sổ Cài đặt của What's up. Mỗi nhắc nhở có tiêu đề, nội dung tự do và một lịch (khoảng thời gian dùng máy hoặc giờ cố định theo các ngày trong tuần). Tới lúc, app hiện popup với nội dung đó và giữ một hàng cho nhắc nhở ấy trong danh sách và widget.

**Constraints.**
- Chỉ phía client macOS. Server, envelope, CLI và giao thức đồng bộ không đổi.
- Nhắc nhở chỉ chạy khi app đang chạy (app đã tự chạy khi đăng nhập). Không thêm tiến trình nền hay launchd.
- Mục cục bộ không bao giờ gửi request lên server và không bị `replaceAll` hay `apply(events:)` xoá.
- Popup đi qua `PopupPolicy` hiện có: chế độ yên lặng chặn popup nhưng hàng trong danh sách vẫn được làm mới.
- App Sandbox giữ nguyên; không xin quyền Accessibility.
- Cách đếm thời gian dùng máy (mặc định đề xuất): cộng dồn thời gian màn hình bật và máy không khoá; một khoảng nghỉ (không có thao tác chuột/bàn phím, khoá màn hình hoặc ngủ) dài từ 5 phút trở lên đặt bộ đếm về 0. Khoảng không thao tác ngắn hơn vẫn tính là đang dùng (đọc, xem video).
- Giờ cố định bị lỡ vì máy ngủ được nhắc bù một lần khi máy thức, nếu trễ không quá 1 giờ; trễ hơn thì bỏ.

**Non-goals.** Đồng bộ nhắc nhở giữa các máy Mac; cú pháp cron; thông báo của Notification Center; báo lại sau (snooze) và âm thanh; nhắc khi app không chạy; bản iPhone; đổi server hay envelope.

**Acceptance criteria.**
1. Tạo nhắc nhở "Nhìn xa 6 m" với lịch 20 phút dùng máy; sau 20 phút dùng liên tục, popup hiện đúng tiêu đề và nội dung.
2. Nghỉ (không thao tác, khoá hoặc ngủ) từ 5 phút trở lên rồi dùng lại: lần nhắc kế tiếp tới sau 20 phút kể từ lúc quay lại, không sớm hơn.
3. Mỗi nhắc nhở chỉ có một hàng trong danh sách và widget; mỗi lần nhắc hàng đó lên đầu và trở về chưa đọc.
4. Nhắc nhở giờ cố định hiện đúng giờ vào các ngày đã chọn; lỡ vì máy ngủ thì nhắc bù khi máy thức nếu trễ không quá 1 giờ.
5. Bật chế độ yên lặng: không có popup, hàng trong danh sách vẫn được làm mới.
6. Đã đọc và xoá trên hàng cục bộ hoạt động từ danh sách và widget, không sinh request nào tới Worker; đối chiếu đầy đủ với server không làm mất hàng cục bộ. Xoá hàng chỉ ẩn nó tới lần nhắc kế tiếp; tắt nhắc nhở mới dừng nhắc.
7. Nhắc nhở còn nguyên sau khi thoát và mở lại app; sửa, bật/tắt, xoá trong Cài đặt có hiệu lực ngay, không cần chạy lại app.
8. `swift test` có test cho bộ đếm thời gian dùng máy, tính lần nhắc kế tiếp của giờ cố định, và việc mục cục bộ sống sót qua `replaceAll` mà không vào hàng đợi.

## Trade-offs

| Hướng | Giả định chịu lực | Hỏng trước khi |
|---|---|---|
| **A. Mục cục bộ trong `ItemStore`** (đề xuất): nhắc nhở thành `Item` `kind: notification` với id `local-reminder-<uuid>`; store bỏ qua chúng khi `replaceAll` và áp đã đọc/xoá trực tiếp thay vì xếp hàng. Định nghĩa nhắc nhở lưu riêng (`reminders.json` cạnh `store.json`). | Mọi chỗ đọc mục (danh sách, widget, số chưa đọc, deep link, popup) đã đi qua `ItemStore`/`store.json`, nên chỉ cần sửa ở store. | Có đường nào gửi thao tác lên server mà không qua `enqueue`/`drain`; khi đó mục cục bộ lọt lên server (chỉ nhận 404, vô hại). |
| **B. Kho cục bộ riêng, gộp khi hiển thị**: file riêng, danh sách, widget và số chưa đọc đọc cả hai nguồn. | Gộp ở mỗi chỗ hiển thị giữ đúng thứ tự, số đếm và chính sách reload widget. | Quên gộp ở một chỗ (ví dụ `WidgetSnapshot` hay số chưa đọc trên icon Peek) làm hai nơi lệch nhau. |
| **C. Đi qua server**: launchd chạy `os-widget publish` theo lịch. | Máy có mạng và có token publish. | Không đếm được thời gian dùng máy; mọi Mac cùng nhận nhắc; mất mạng là không nhắc. Trái với "local". |

Chọn A: ít chỗ sửa nhất và giữ một nguồn dữ liệu cho mọi giao diện. Bỏ C vì không đáp ứng loại lịch "thời gian dùng máy".

Better approaches: none — hướng được chọn chính là điều ticket yêu cầu (nhắc nhở cục bộ hiển thị trong widget), bằng chứng là `ItemStore` đã là nguồn duy nhất cho popup, danh sách và widget.

## Rủi ro cần kiểm khi lập plan

- `CGEventSource.secondsSinceLastEventType` trong App Sandbox: cần kiểm trên máy rằng gọi được mà không xin quyền. Nếu không, dùng thông báo khoá/ngủ của `NSWorkspace` và `DistributedNotificationCenter` (`com.apple.screenIsLocked`) để phát hiện nghỉ, chấp nhận mất phát hiện "ngồi im không khoá máy".
- Reload widget: mỗi lần nhắc tạo một lần reload; 20 phút một lần là khoảng 30–40 lần một ngày, cần cộng vào ngân sách reload hiện tại.
- Cài đặt popup theo `kind`: tắt popup cho `notification` cũng tắt popup của nhắc nhở. Chấp nhận, hoặc thêm một công tắc riêng cho nhắc nhở nếu người dùng muốn.

## Câu hỏi còn mở

- Ngưỡng nghỉ 5 phút và giới hạn nhắc bù 1 giờ là mặc định đề xuất; có cần cho người dùng chỉnh không?
