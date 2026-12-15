# Roadmap: os-widget

Cập nhật: 2026-12-14. Yêu cầu nằm ở [prd.md](prd.md), thiết kế ở [architecture.md](architecture.md).

Roadmap xếp theo thứ tự và điều kiện hoàn thành, không gắn ngày. Mỗi giai đoạn kết thúc bằng một thứ chạy được và kiểm chứng được.

## Tổng quan

| Giai đoạn | Kết quả | Phụ thuộc |
|---|---|---|
| 0. Kiểm chứng | Biết chắc bốn giả định rủi ro nhất đúng hay sai | Không |
| 1. Server | Publish và đọc được mục qua API thật | 0 (chỉ thử nghiệm D) |
| 2. App thanh menu | Mục mới hiện ở popup, đồng bộ đã đọc và xoá | 1; thử nghiệm A, B, C |
| 3. Widget | Mục mới nhất nằm đầu widget trên desktop | 2; thử nghiệm A, B |
| 4. Từ vựng | Thẻ từ vựng đầy đủ, tự gửi theo chu kỳ | 2 |
| 5. Hoàn thiện | Dùng hằng ngày trên MacBook (bỏ máy thứ hai, D37) | 3, 4 |
| 6. Gói ngôn ngữ | Từ vựng theo gói, nhập từ file Excel hoặc JSON | 4 |
| 7. Cửa hàng gói ngôn ngữ | Tài khoản gắn với máy Mac, cửa hàng gói ngôn ngữ trên web, mỗi người nhịp gửi riêng | 6 |
| Sau này | iPhone, Windows | 5 |

Giai đoạn 3 và 4 độc lập với nhau, làm theo thứ tự nào cũng được.

## Giai đoạn 0: Kiểm chứng

Mục đích là trả lời bốn câu hỏi có thể làm đổi thiết kế, bằng mã thử nghiệm bỏ đi được.

| Thử nghiệm | Câu hỏi | Nếu thất bại |
|---|---|---|
| A. App và widget với tài khoản miễn phí | App Groups có dùng được không? Sau 7 ngày app có còn chạy không? | Widget lấy dữ liệu qua localhost; cân nhắc tài khoản trả phí. |
| B. Độ trễ widget | App nền yêu cầu làm mới thì widget cập nhật sau bao lâu, được bao nhiêu lần mỗi ngày? | Thay widget bằng cửa sổ SwiftUI ở tầng desktop. |
| C. Popup tự mở | Popup tự mở có cướp focus khi đang gõ ở app khác không? | Dùng panel không kích hoạt. |
| D. Worker Rust với Supabase | Worker Rust có đọc, ghi Supabase qua REST trong 10 ms CPU không? | Viết Worker bằng TypeScript. |

**Hoàn thành khi:** mỗi câu hỏi có câu trả lời kèm số đo, và architecture.md được cập nhật theo kết quả. Giai đoạn 1 chỉ cần kết quả D. A và B phải có kết quả trước Giai đoạn 2 và 3; C phải có kết quả trước Giai đoạn 2. Thử nghiệm A cần một tuần chờ để biết về hạn 7 ngày.

### Kết quả

| Thử nghiệm | Trạng thái |
|---|---|
| D | Xong. Worker Rust đọc, ghi Supabase qua REST được, nhưng trượt ngưỡng p99 ≤ 5 ms đặt ra: `POST /items` p50 2 ms, p99 11 ms; `GET /events` p50 3 ms, p99 7 ms (hai lần đo, 140–147 request mỗi endpoint). Request trúng isolate mới tốn 16–21 ms, vượt hạn mức 10 ms nhưng không bị chặn. Dung lượng 563.08 KiB chưa nén, dưới hạn mức 64 MiB. Chủ dự án quyết định giữ Rust và chấp nhận rủi ro (architecture.md mục 9). |
| A | Xong. App thử nghiệm cài ngày 2026-11-22, ký bằng Personal Team miễn phí, không có provisioning profile. Kiểm ngày 8 (2026-11-30) đạt: app còn chạy và widget còn đọc App Group, nên giữ nhánh "A đạt", không build lại định kỳ ([a-day-8.md](../plans/261127-2230-m5-hoan-thien/reports/a-day-8.md)). |
| B | Xong. Reload được cho phép: widget vẽ lại sau p50 66 ms, p90 84 ms, tối đa 270 ms (69 mẫu); bị throttle khi gọi dồn (chạy lại mỗi 5 s, chậm nhất 3,2 s). Đề xuất NFR-2: mục mới hiện trong 5 s ở ≥ 95% trường hợp khi app chạy; ngân sách reload nền chưa đo ([b-results.md](../plans/261122-0754-m0-kiem-chung-worker-rust/reports/b-results.md)). |
| C | Ngày 1 đạt: panel không kích hoạt tự mở mà không lấy focus khỏi TextEdit đang gõ. |

## Giai đoạn 1: Server

- Tạo bảng `items`, `events`, trigger ghi sự kiện và chính sách RLS trên Supabase.
- Crate `envelope` với ba loại: `notification`, `vocab`, `generic`.
- Worker với năm endpoint và hai token. `GET /events` nhận tham số `limit` (mặc định 100, tối đa 100), vì đọc 159 sự kiện một lần đã tốn 15–19 ms CPU. Client lấy `seq` cuối cùng làm `since` cho lần gọi sau và gọi tiếp khi nhận đủ một trang.
- CLI publish dùng lại crate `envelope`.
- Tác vụ định kỳ dọn mục hết hạn, mục đã xoá và sự kiện cũ.

**Hoàn thành khi:**

1. CLI publish một mục và `GET /events` trả về mục đó.
2. Envelope sai định dạng bị từ chối với thông báo nêu rõ trường sai.
3. Publish hai lần cùng `dedupe_key` chỉ tạo một mục.
4. Đánh dấu đã đọc và xoá sinh đúng sự kiện.
5. Request thiếu token hoặc dùng sai loại token bị từ chối.
6. Khoá anon đọc được `events` nhưng không đọc được `items`.

### Kết quả

Xong ngày 2026-11-23. Sáu tiêu chí đạt trên Worker đã deploy, kiểm bằng `scripts/acceptance-server.sh`; đầu ra ở [báo cáo nghiệm thu](../plans/261123-0159-m1-server/reports/acceptance.md).

| Tiêu chí | Kết quả |
|---|---|
| 1 | Đạt. `os-widget publish` in `id`; `GET /events` có `item.created` kèm đúng mục đó. |
| 2 | Đạt. Thiếu `title`, `vocab` thiếu `definition` (`field` là `body.meanings[0]`) và `kind` lạ (`field` là `kind`) đều trả 400 nêu trường sai. |
| 3 | Đạt. Lần đầu 201, lần hai 200 cùng `id`, chỉ một `item.created`. |
| 4 | Đạt. Đã đọc, bỏ đọc và xoá sinh `item.read`, `item.unread`, `item.deleted`; làm lại không sinh thêm sự kiện; `PATCH` sau khi xoá trả 404. |
| 5 | Đạt. Thiếu token và token sai trả 401; token client gọi `POST /items` và token publish gọi `GET /events` trả 403. |
| 6 | Đạt. Khoá publishable đọc được `events`; đọc `items` và gọi `rpc/purge_old_rows` đều bị từ chối (401). |

Thêm: `GET /events` giới hạn 100 sự kiện mỗi trang và từ chối `limit=0`; mục không đặt `ttl` hết hạn sau đúng 7 ngày; tác vụ dọn chạy mỗi ngày bằng `pg_cron`; `SPIKE_TOKEN` đã bị gỡ. Dung lượng Worker mới: 656.64 KiB chưa nén, 216.96 KiB sau gzip.

## Giai đoạn 2: App thanh menu

- App agent với icon thanh menu, chạy khi đăng nhập.
- Sync engine: tín hiệu Realtime, fetch theo cursor, poll dự phòng, bắt kịp sau khi ngủ hoặc mất mạng.
- Kho cục bộ và hàng đợi thao tác.
- Popup tự mở, tự đóng sau 30 giây; gộp nhiều mục tới cùng lúc; bật tắt theo loại nội dung và chế độ yên lặng.
- Danh sách mục, dấu báo chưa đọc, đã đọc và xoá.
- View cho `notification`, `generic` và hiển thị dự phòng cho loại lạ.

**Hoàn thành khi:** đạt các tiêu chí 1, 3, 4 và 6 ở mục 10 của PRD, và popup không cướp focus khi đang gõ.

### Kết quả

Xong ngày 2026-11-24 (tiêu chí 4 hoãn tới khi có máy thứ hai, theo quyết định của chủ dự án). App cài trên MacBook ngày 2026-11-23 từ `apps/macos/` (ký Personal Team, kho `store.json` trong group container, xem [architecture.md](architecture.md#app-thanh-menu-đã-làm-giai-đoạn-2) §6), kiểm bằng `scripts/acceptance-menu-bar.sh`; đầu ra ở [báo cáo nghiệm thu](../plans/261123-1547-m2-menu-bar-app/reports/acceptance.md). Theo quyết định của chủ dự án, M2 chỉ cài trên MacBook; thiết bị thứ hai ở tiêu chí 3 được giả bằng API với token client, kiểm với Mac mini thật chuyển sang Giai đoạn 5.

| Tiêu chí | Kết quả |
|---|---|
| 1 | Đạt. Popup hiện sau 781 ms (các lần kiểm khác 334–650 ms), đo từ `created_at` tới dòng log `popup.shown`; tín hiệu Realtime tới trong khoảng 0,4 s. |
| 3 | Đạt trên một máy. Đã đọc đặt bằng API tới app trong dưới 1 s; bấm đã đọc trên app thì `GET /items` có `read_at` và `GET /events` có `item.read`. |
| 4 | Hoãn: chưa có máy thứ hai chạy CLI. Kiểm bằng `scripts/acceptance-menu-bar.sh 4` khi có máy thứ hai (cùng lúc với Giai đoạn 5). |
| 6 | Đạt. Mục `vocab` (app chưa có view riêng) hiện `title` và `summary` bằng view dự phòng; `kind` không tồn tại có unit test. |
| Focus | Đạt. Popup tự mở khi đang gõ TextEdit: `lsappinfo front` là TextEdit trước và sau khi popup hiện, ký tự gõ vẫn vào TextEdit. |

Phát hiện khi nghiệm thu và đã sửa: danh sách mục không tự đóng khi bấm sang app khác, nên popup bị chặn tới khi người dùng đóng danh sách; app nay tự đóng danh sách khi mất active hoặc khi có cú bấm ở app khác (chi tiết trong báo cáo nghiệm thu).

Một đêm ngủ máy (bắt kịp sau khi thức): đạt. Đêm 2026-11-26 tới 27 máy ngủ lúc 22:07:16 và thức lúc 08:56:12; vòng sync đầu sau khi thức (08:56:13) áp 2 mục mới, xem mục 7 của [báo cáo nghiệm thu widget](../plans/261124-1415-m3-widget/reports/acceptance.md).

Còn chờ khi M2 đóng, nay đã khép lại ở Giai đoạn 5:

- Kiểm ngày 8 của thử nghiệm A (2026-11-30): đạt, app giữ nhánh "A đạt" (ký Personal Team, kho trong group container), không build lại định kỳ.
- Đăng xuất rồi đăng nhập lại (app tự chạy): **không kiểm trên máy thật**; operator chấp nhận ngày 2026-11-30. Việc tự chạy chỉ có bằng chứng là bản đăng ký `SMAppService` thành công ở lần chạy đầu.
- Tiêu chí 4 (PRD §10.4) với một Mac thứ hai chạy CLI: **không còn được chứng minh**. Operator bỏ máy thứ hai khỏi Giai đoạn 5 ngày 2026-11-27 (D37); runner GitHub Actions của blog và nơi chạy Hermes làm "máy khác" gửi vào kênh.

Ghi chú cho Giai đoạn 3: thử nghiệm B cho thấy widget vẽ lại trong khoảng 0,1 s khi app được phép reload, nên giữ WidgetKit; app phải gộp các lần reload, không quá một lần mỗi 5 giây, và ngân sách reload khi app chạy nền còn phải đo. View thẻ và kho nằm trong `OSWidgetKit`, M2 không gọi `WidgetCenter`, nên nếu cần vẫn chuyển được sang cửa sổ desktop dùng lại package này. Ở M2 chỉ app ghi `store.json`; nếu nút trong widget ghi hàng đợi thì Giai đoạn 3 phải phối hợp ghi giữa hai tiến trình.

## Giai đoạn 3: Widget

- Widget extension đọc kho dùng chung, cỡ vừa và cỡ lớn.
- Mục mới nhất nằm trên cùng; bố cục rút gọn cho từng loại.
- Nút đã đọc và xoá ngay trong widget.
- App chỉ yêu cầu làm mới khi nội dung widget đổi.

**Hoàn thành khi:** đạt tiêu chí 2 ở mục 10 của PRD; thao tác đã đọc trong widget đồng bộ sang máy kia; số lần làm mới trong một ngày dùng thật nằm dưới mức đo được ở thử nghiệm B.

### Kết quả

Xong ngày 2026-11-27 (kiểm với Mac mini thật hoãn sang Giai đoạn 5, như Giai đoạn 2). Widget cài trên MacBook ngày 2026-11-24 15:02 từ `apps/macos/` (target `OSWidgetWidget`, kho `store.json` và hộp thư thao tác trong group container, xem [architecture.md](architecture.md#widget-đã-làm-giai-đoạn-3) §6), kiểm bằng `scripts/acceptance-widget.sh`; đầu ra ở [báo cáo nghiệm thu](../plans/261124-1415-m3-widget/reports/acceptance.md) và [đếm một ngày](../plans/261124-1415-m3-widget/reports/reload-day.md).

| Điều kiện | Kết quả |
|---|---|
| Tiêu chí 2 (PRD §10.2) | Đạt. Mục mới nằm trên cùng ở cả cỡ vừa và cỡ lớn; trễ từ `sync.applied` tới `widget.timeline` lớn nhất mỗi lần trong 5 lần là 101, 117, 139, 199 và 251 ms; operator xác nhận. |
| Đã đọc từ widget lên server | Đạt. Bấm trên widget: intent, rút hộp thư sau 214 ms, rồi `item.read` trên server (`item.deleted` cho nút xoá, sau 218 ms). Bấm khi app đã thoát: widget đổi sau 30 ms, thao tác gửi khi mở lại app. Bấm khi mất mạng: gửi 0,4 s sau khi có mạng lại. |
| Số lần làm mới trong một ngày | Đạt. Lần đếm đầu (24 giờ từ 2026-11-24 15:28) có 45 yêu cầu, trên ngưỡng 40, nhưng cả 45 thuộc lúc nghiệm thu và phần dùng thật không có thẻ nào. Theo quyết định của chủ dự án, đếm lại 12 giờ dùng thật ngày 2026-11-27 (08:56:41 tới 20:56:41) với ngưỡng 20: 12 yêu cầu, không cặp nào cách nhau dưới 5 s (nhỏ nhất 5290 ms), 100% có timeline trong 5 s (ngưỡng 95%, lớn nhất 178 ms). |

Phát hiện khi nghiệm thu: mỗi lần bấm nút trên widget gây khoảng 2 reload (một ngay sau khi rút hộp thư, một sau khoảng 5 giây khi sync áp lại trạng thái từ server), nên một ngày dùng nhiều nút tiêu ngân sách nhanh hơn số mục mới. Bản build trong derived data được đăng ký thành widget thứ hai cùng bundle id và phải gỡ trước khi thêm widget.

Một đêm ngủ máy (2026-11-26 tới 27, thẻ vocab mỗi 5 phút): sau khi máy thức lúc 08:56:12, vòng sync đầu áp 2 thẻ mới và đúng một reload theo sau, widget hiện thẻ mới trên cùng sau khoảng 0,2 s.

Từng hoãn sang Giai đoạn 5, nay **không còn được chứng minh**: thao tác đã đọc trong widget đồng bộ sang một Mac khác thật (operator bỏ máy thứ hai ngày 2026-11-27, D37). Phần đã kiểm là thao tác trong widget tới server trên MacBook, và máy thứ hai giả bằng API với token client như ở Giai đoạn 3.

## Giai đoạn 4: Từ vựng

- View `vocab` đầy đủ ở popup và danh sách; bố cục rút gọn ở widget.
- Phát âm bằng bộ đọc của hệ thống, hoặc `audio_url` nếu có.
- Bảng `vocab_words` và `settings`; endpoint nạp từ.
- Lệnh `ingest` nạp từ một API từ điển công khai trước, sau đó từ sách.
- Cron Trigger gửi một từ chưa gửi theo chu kỳ, mặc định 1 giờ, chỉnh bằng bảng `settings`.

**Hoàn thành khi:**

1. Đạt tiêu chí 5 ở mục 10 của PRD.
2. Nạp một danh sách từ qua API từ điển tạo ra các mục đủ trường; nạp lại không tạo bản trùng.
3. Nạp một cuốn sách tạo ra các từ kèm câu ngữ cảnh lấy từ sách.
4. Đổi chu kỳ trong `settings` có hiệu lực mà không phải deploy lại.
5. Khi hết từ, hệ thống dừng hoặc quay vòng đúng theo cấu hình.

Nạp từ API làm trước vì đơn giản hơn và đủ để có bộ từ dùng được; nạp từ sách cần thêm bước tách từ và chọn từ đáng học. API từ điển là Free Dictionary API, sách ở dạng `.txt` (mục 11 của PRD).

### Kết quả

Xong ngày 2026-11-27. Server (bảng `vocab_words` và `settings`, `POST /vocab/words`, Cron Trigger `*/5 * * * *` gọi hàm SQL `vocab_tick`) chạy trên bản deploy từ 2026-11-24; bộ từ thật gồm 62 từ (17 từ mẫu nạp qua API và 45 từ của "Pride and Prejudice"). App có thẻ `vocab` cài lại trên MacBook ngày 2026-11-27 21:53:57. Thiết kế ở [architecture.md](architecture.md#44-bộ-từ-vựng) §4.4 và §6 ("Thẻ từ vựng đã làm"); đầu ra ở [nghiệm thu server](../plans/261124-1415-m4-vocab/reports/acceptance-server.md) (`scripts/acceptance-vocab.sh`) và [nghiệm thu thẻ](../plans/261124-1415-m4-vocab/reports/acceptance.md).

| Điều kiện | Kết quả |
|---|---|
| 1. Tiêu chí 5 (PRD §10.5) | Đạt. Thẻ đủ mọi trường hiện đủ ở popup và danh sách; bấm nút phát `audio_url` (`pronounce.play source=audio`), mục vẫn chưa đọc; thẻ không có `audio_url` đọc bằng bộ đọc hệ thống (`source=speech`); widget hiện bố cục rút gọn ở cỡ vừa và cỡ lớn, không có nút phát âm. Nút được bấm trong danh sách; log không có lần bấm nào trên chính popup, nhưng popup và danh sách dùng cùng view `VocabCardView`. Thẻ do cron gửi không được kiểm bằng tay ở phase này (quyết định của chủ dự án). |
| 2. Nạp danh sách từ qua API, nạp lại không trùng | Đạt. 17 từ mẫu: `stored 17, skipped 0`. Nạp lại một danh sách 4 từ (3 từ đã có) hai lần: số dòng giữ 62, không có bản trùng. |
| 3. Nạp sách tạo từ kèm câu ngữ cảnh | Đạt. 50 từ chọn từ "Pride and Prejudice" (`.txt` của Project Gutenberg): `stored 45, skipped 5`, mỗi từ có `context` lấy từ sách. |
| 4. Đổi chu kỳ không cần deploy | Đạt. Đặt 5 phút: các thẻ cách nhau 300–301 giây từ lần cron kế tiếp; đặt 15 phút: thẻ kế tiếp sau 899 giây. |
| 5. Hết từ thì dừng hoặc quay vòng theo cấu hình | Đạt. Test pgTAP cục bộ cho cả `stop` và `rotate`; trên live (`rotate`) bộ 62 từ quay vòng hai lần trong một đêm, không gửi lại ngay từ vừa gửi, 0 mục thiếu từ hay nghĩa. |

CPU đo trên bản deploy (architecture §8): lần chạy cron p50 9 ms, lớn nhất 17 ms; `POST /vocab/words` p50 7 ms, lớn nhất 28 ms; mọi lần `ok`, không lần nào bị chặn, nên không cần đường dự phòng `pg_cron`.

Phát hiện khi nghiệm thu: URL audio của Free Dictionary API (`api.dictionaryapi.dev/media/...`) hiện trả 403, nên thẻ do cron gửi phát âm bằng bộ đọc hệ thống qua đường dự phòng (`pronounce.fallback reason=load`); đường phát file được kiểm bằng một thẻ publish tay. Với bản Gutenberg đầy đủ, 50 từ chọn được đều nằm trong lời tựa, nên lần nạp sách dùng bản đã cắt tay phần lời tựa.

## Giai đoạn 5: Hoàn thiện

- Cài và chạy trên MacBook. Mac mini đã được operator bỏ khỏi Giai đoạn 5 ngày 2026-11-27 (D37), nên chỉ còn một máy.
- Tiêu chí 4 của Giai đoạn 2 (PRD §10.4) với một Mac thứ hai không còn được kiểm, cũng theo D37; bên gửi thật (runner GitHub Actions của blog, nơi chạy Hermes) làm "máy khác".
- App báo rõ khi server không phản hồi hoặc token sai.
- Tích hợp ba bên gửi thật: nhóm agent blog, Hermes, bộ sinh từ vựng.
- Hướng dẫn cài đặt, cấu hình token và cách thêm một loại nội dung mới.
- Theo dõi mức dùng Cloudflare và Supabase trong một tuần.

**Hoàn thành khi:** đạt đủ bảy tiêu chí ở mục 10 của PRD **trên MacBook**, với bên gửi thật làm "máy khác". Bản gốc yêu cầu "trên cả hai máy"; operator bỏ máy thứ hai ngày 2026-11-27 (D37), nên phần chỉ máy thứ hai chứng minh được (PRD §10.3 và §10.4 với Mac thứ hai thật, thao tác widget sang Mac khác) không còn được chứng minh.

Hướng dẫn cài đặt, cấu hình token và thêm loại nội dung mới: [setup-guide.md](setup-guide.md).

### Kết quả

Xong ngày 2026-12-13 theo quyết định của chủ dự án ([plan M5](../plans/261127-2230-m5-hoan-thien/plan.md)). App báo lỗi server và token sai, có circuit breaker và giới hạn tần suất; blog, Hermes và `vocab_tick` gửi vào cùng kênh; hướng dẫn ở [setup-guide.md](setup-guide.md). Nghiệm thu trên MacBook ngày 2026-11-30 ([báo cáo](../plans/261127-2230-m5-hoan-thien/reports/acceptance-macbook.md)).

| Tiêu chí PRD §10 | Kết quả |
|---|---|
| 1. Popup trong 5 giây khi publish từ máy khác | Đạt. Mục blog từ runner GitHub Actions: `latency_ms=1159`; mục Hermes đầu tiên 1193 ms. |
| 2. Cùng mục ở đầu widget và đầu danh sách | Đạt. Chậm nhất mỗi vòng 156–255 ms. |
| 3. Đã đọc đồng bộ | Đạt với thiết bị kia giả bằng API; Mac thứ hai thật không còn được chứng minh (D37). |
| 4. Tắt mạng, publish ba mục, bật lại | Không kiểm được; chủ dự án chấp nhận. |
| 5. Thẻ từ vựng đủ trường và phát âm | Đạt trong danh sách; bấm trên popup được chấp nhận bằng thẻ thử. |
| 6. Mục `kind` lạ hiện `title` và `summary` | Đạt. |
| 7. Mức dùng trong hạn mức sau một tuần | Đóng bằng quyết định của chủ dự án, không chạy tuần 7 ngày. Ngày đo duy nhất (2026-11-27): 511 lần gọi trên 100.000, `exceededCpu` 0, DB 2,4% hạn mức, CPU p99 40,2 ms do isolate khởi động nguội ([usage-week.md](../plans/261127-2230-m5-hoan-thien/reports/usage-week.md)). |

## Sau Giai đoạn 5: đã làm

| Hạng mục | Xong ngày | Plan |
|---|---|---|
| Làm lại giao diện, đổi tên hiển thị thành "What's up", năm bảng màu theo khung giờ, widget Aurora | 2026-12-01 | [whats-up-redesign](../plans/261130-1152-whats-up-redesign/plan.md), [follow-ups](../plans/261201-1100-whats-up-follow-ups/plan.md) |
| Lời nhắc cục bộ theo thời gian dùng máy hoặc giờ cố định | 2026-12-02 | [local-reminders](../plans/261201-1150-local-reminders/plan.md) |
| Sẻ thay Peek làm icon thanh menu (22 pt) và app icon | 2026-12-07 | [sparrow-icon](../plans/261207-0320-sparrow-icon/plan.md) (PR #3) |

## Giai đoạn 6: Gói ngôn ngữ

- Thay bảng `vocab_words` bằng gói ngôn ngữ, mục trong gói và bản dịch theo ngôn ngữ, giữ nguyên việc gửi thẻ hiện có.
- Chủ dự án nhập file Excel hoặc JSON đã dịch sẵn (từ, cụm từ, thành ngữ, collocation) vào một gói có ngôn ngữ gốc và ngôn ngữ đích rõ ràng, qua CLI. Nhập là đường ghi duy nhất vào mục của gói; lệnh `ingest` và pipeline dịch máy đã bỏ (quyết định của chủ dự án, 2026-12-12). Định dạng ở [pack-import-format.md](pack-import-format.md).
- App hiện thẻ theo loại mục và chỉ hiện một ngôn ngữ đã chọn.

### Kết quả

Xong ngày 2026-12-12. Schema gói nghiệm thu live ngày 2026-12-07 ([plan](../plans/261202-1450-language-pack-schema/plan.md), PR #2); nhập gói nghiệm thu live ngày 2026-12-12 ([plan](../plans/261202-1505-enrichment-pipeline/plan.md)); sửa hiển thị một ngôn ngữ và thu gọn mục ngay ở PR #4.

## Giai đoạn 7: Cửa hàng gói ngôn ngữ

- Tài khoản tạo từ app Mac bằng địa chỉ gmail (chỉ kiểm tra định dạng, không xác thực email); máy Mac thứ hai vào cùng tài khoản bằng mã từ máy đã liên kết.
- Đăng nhập web bằng gmail và mã 6 số hiện trong app Mac; trang web tĩnh theo [bộ design web](web-design-system.md).
- Web là cửa hàng gói: xem gói, trang gói, "Lấy gói" vào thư viện (chưa có thanh toán), bật tắt gói đã có, chu kỳ và bật tắt gửi, từ đã thuộc. Web không hiện thẻ hay thông báo.
- Mỗi người chỉ nhận mục và tín hiệu Realtime của mình; không nhận lại một từ trong cùng ngày, không nhận từ đã thuộc. App Mac hiện bản dịch theo ngôn ngữ chọn trong app.
- Trang quản trị cho chủ dự án; sau đó là trang nhập gói trên web.

Đã triển khai, chờ chủ dự án nghiệm thu. Plan: [multi-user-web-app](../plans/261202-1503-multi-user-web-app/plan.md) (sửa ngày 2026-12-13: bỏ Clerk, chuyển sang cửa hàng gói).

### Kết quả

Triển khai ngày 2026-12-14. Migration `20261214000000_multi_user.sql` và migration thu hẹp `20261214000100_contract_items.sql` đã lên live; Worker mới phục vụ cả API và các trang web (`/`, `/pack?slug=`, `/library`, `/admin`, `/login`) trên cùng origin `workers.dev`; dòng chủ dự án đã gắn với gmail của chủ dự án; token cũ của Mac chủ dự án được giữ làm một máy của tài khoản chủ dự án; secret `CLIENT_TOKEN` của Worker bị bỏ. Yêu cầu ở [prd.md](prd.md) (FR-26 đến FR-38), thiết kế ở [architecture §4.5](architecture.md#45-tài-khoản-phiên-web-và-gửi-theo-từng-người), vận hành ở [hướng dẫn §8](setup-guide.md#8-tài-khoản-web-và-vận-hành). Theo plan, không có test mới và không kiểm live trong giai đoạn này: chủ dự án tự kiểm và nghiệm thu. Các bộ test cũ bị vỡ vì thay đổi được liệt kê trong báo cáo các phase của plan.

## Sau này

| Hạng mục | Việc chính | Điều kiện trước |
|---|---|---|
| iPhone | App và widget iOS dùng lại package dùng chung; thêm đường push của Apple ở server. | Tài khoản Apple trả phí. |
| Windows | Client khay hệ thống và widget provider chuyển envelope sang Adaptive Cards. | Quyết định chọn C# với WinUI 3 hay Tauri. |
| Loại nội dung mới | Thêm `kind` theo quy tắc ở mục 3.3 của architecture.md. | Không. |

## Việc cần quyết định trước khi bắt đầu

Không còn việc nào.

Đã chốt: hành vi popup theo FR-6 đến FR-10c của PRD, thời gian popup hiển thị là 30 giây; thời hạn tồn tại mặc định của một mục khi bên gửi không đặt `ttl` là 7 ngày (2026-11-23); API từ điển là Free Dictionary API và sách ở dạng `.txt`, EPUB để sau (quyết định của chủ dự án, 2026-11-24; PRD mục 11 câu 1).
