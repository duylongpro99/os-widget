# Brainstorm: web app nhiều người dùng, gói ngôn ngữ và pipeline nạp, dịch

Ngày: 2026-12-02. Trạng thái: đã trả lời đủ câu hỏi thiết kế; sẵn sàng lập plan.

## Bối cảnh đã kiểm

- PRD mục 3 và 4 đang ghi hệ thống chỉ có một người dùng; "nhiều người dùng, tài khoản, phân quyền" và "phân phối cho người khác" nằm ngoài phạm vi. Hướng mới đảo ngược hai dòng đó, nên PRD, architecture và roadmap phải cập nhật cùng plan.
- Server hiện không có khái niệm người dùng. `items`, `events`, `vocab_words` và `settings` đều dùng chung; xác thực là hai token cố định (publish và client).
- `vocab_tick()` chọn ngẫu nhiên một từ có `sent_at` rỗng trong toàn bảng và quay vòng khi hết từ. Trạng thái "đã gửi" là của từ, không phải của người dùng.
- Hiện **không có bản dịch nào**. Nghĩa trong thẻ `vocab` là định nghĩa tiếng Anh lấy từ Free Dictionary API; thẻ hiện tiếng Anh vì nguồn là tiếng Anh, không phải vì ngôn ngữ của máy.
- Việc làm giàu từ (tra Free Dictionary API) hiện chạy trong CLI trên máy (`os-widget ingest`), không chạy trên server.
- Hạn mức CPU 10 ms của Worker không tính thời gian chờ request ra ngoài (architecture mục 8: "Thời gian chờ Supabase không tính"). Một bước pipeline chủ yếu là gọi API ngoài vì vậy chạy được trong Worker nếu chia lô nhỏ.
- Khoá anon trong app đọc được toàn bộ bảng `events` (`seq`, `type`, `item_id`) để nhận tín hiệu Realtime. Khi có nhiều người dùng, mỗi app sẽ nhận tín hiệu của mọi người.

## Quyết định của chủ dự án

| Câu hỏi | Quyết định |
|---|---|
| Người dùng khác nhận thẻ qua đâu | Qua app macOS và widget hiện tại; giả định app phát hành hoặc cài được cho người khác. |
| Nền tảng web | Cloudflare, gọi Worker Rust hiện có. |
| Ngôn ngữ đích ban đầu | Chỉ tiếng Việt. |
| Phạm vi bản dịch | Nghĩa ngắn, định nghĩa và câu ví dụ. |
| Cách dịch | Không dùng LLM. Một pipeline nạp riêng làm giàu dataset và dịch sang bất kỳ ngôn ngữ đích nào. Admin quản lý pipeline: tạo gói, nạp từ ngôn ngữ gốc, kích hoạt dịch sang ngôn ngữ đích. |
| Quản lý gói trên web | Có. Hướng sau này là bán gói ngôn ngữ. |
| Thời điểm dịch | Dịch sẵn vào dataset của gói. Không dịch lúc gửi thẻ hay lúc hiển thị. |
| Dịch vụ dịch | Xoay vòng cả ba gói miễn phí: Azure Translator F0 (2 triệu ký tự mỗi tháng), Google Cloud Translation (500.000 ký tự mỗi tháng, tính bằng khoản tín dụng 10 USD) và DeepL API Free (500.000 ký tự mỗi tháng). |
| Sửa bản dịch | Admin export bản dịch của gói ra file, sửa, rồi import lại. |
| Phong cách dịch | Dịch sát cách dùng thực tế, theo ngữ cảnh, không dịch nghĩa đen theo từ điển. Bỏ phương án từ điển song ngữ Wiktionary. |

## Hợp đồng

**Outcome.** Một web app trên Cloudflare nơi người dùng đăng nhập bằng Google qua Clerk, chọn gói ngôn ngữ, chọn ngôn ngữ dịch ("theo máy" hoặc một ngôn ngữ cụ thể) và quản lý từ đã thuộc. Mỗi người dùng liên kết app macOS của mình và nhận thẻ từ riêng theo chu kỳ riêng: không lặp từ trong cùng một ngày, và không bao giờ gửi lại từ đã thuộc. Admin (email của chủ dự án) điều khiển một pipeline trên web: tạo gói, nạp danh sách từ gốc, chạy bước làm giàu (phiên âm, nghĩa, ví dụ) và chạy bước dịch sang một ngôn ngữ đích; theo dõi tiến độ và lỗi từng từ.

**Constraints.**

- Giữ Worker Rust, Supabase, Cloudflare và gói miễn phí. Logic chọn từ nằm trong SQL như `vocab_tick()`.
- Không dùng LLM ở bất kỳ bước nào của pipeline. Bản dịch đến từ dịch vụ dịch máy (machine translation) không phải LLM.
- Bản dịch được tạo một lần trong pipeline và lưu vào dataset của gói. Việc gửi thẻ và hiển thị chỉ đọc bản đã lưu, không gọi dịch vụ dịch.
- Không bao giờ phát sinh phí dịch: pipeline tự đếm số ký tự đã gửi cho từng dịch vụ trong tháng và dừng dùng dịch vụ đó trước khi chạm hạn mức miễn phí, kể cả khi dịch vụ chưa báo lỗi (Google tính phí ngay khi vượt khoản tín dụng).
- Mỗi bước pipeline chạy theo lô nhỏ, chịu được việc dừng giữa chừng và chạy lại (idempotent theo từ và theo ngôn ngữ), để vừa hạn mức CPU của Worker và hạn mức miễn phí của dịch vụ dịch.
- Clerk chỉ bật kết nối Google. Vai trò admin xác định ở server bằng email đã xác minh khớp một biến môi trường của Worker.
- Envelope chỉ thêm trường tuỳ chọn (`translations` trong body `vocab`), không tăng `v`; client cũ vẫn hiển thị được thẻ.
- Các bên gửi hiện có (agent blog, Hermes) vẫn chạy với token publish; mục của họ thuộc về admin.
- Thẻ, tín hiệu và trạng thái từ của một người dùng không lộ cho người dùng khác.
- Vì sẽ bán gói, mọi nguồn dữ liệu và dịch vụ dịch dùng trong pipeline phải có giấy phép cho phép dùng thương mại; giấy phép của từng nguồn được ghi lại theo gói.

**Non-goals.**

- Bán gói, thanh toán, quyền truy cập theo gói đã mua. Mô hình dữ liệu để chỗ cho việc này (người dùng gắn với gói), nhưng không làm luồng mua.
- Phát hành thật lên App Store, notarization, tài khoản Apple trả phí.
- Web Push hoặc nhận thẻ trên trình duyệt.
- Gói có ngôn ngữ gốc không phải tiếng Anh. Pipeline thiết kế để thêm nguồn sau, nhưng đợt này chỉ có nguồn làm giàu cho tiếng Anh.
- Nạp từ sách trên web. Tách từ khỏi sách tốn CPU nên vẫn chạy trong CLI; CLI đẩy danh sách từ vào cùng pipeline.
- Spaced repetition, thống kê học tập, bản iPhone, Windows, MCP.

**Acceptance criteria.**

1. Đăng nhập web chỉ có nút Google. Email admin thấy trang quản trị; người khác gọi API quản trị nhận 403.
2. Một người dùng mới liên kết app macOS từ web app (không dán token tay), sau đó chỉ nhận mục và tín hiệu của chính mình; người dùng thứ hai trên máy khác không thấy mục của người thứ nhất.
3. Bộ từ hiện có trở thành gói "English" mà không mất từ hay câu ngữ cảnh. Người dùng bật, tắt được gói và đổi chu kỳ gửi của mình.
4. Với chu kỳ 5 phút trong 24 giờ, không người dùng nào nhận cùng một từ hai lần trong cùng ngày địa phương; khi hết từ trong ngày, tick trả trạng thái riêng và không gửi.
5. Bấm "Đã thuộc" trên thẻ (popup hoặc web) làm từ đó không bao giờ được gửi lại cho người đó; bỏ đánh dấu trên web thì từ quay lại hàng chờ. Có test SQL cho cả hai.
6. Admin tạo một gói mới trên web, dán hoặc tải lên một danh sách từ, chạy làm giàu rồi chạy dịch sang tiếng Việt. Trang gói hiện số từ ở từng trạng thái (chờ, xong, lỗi kèm lý do). Chạy lại một bước không làm trùng từ và không dịch lại từ đã dịch.
7. Từ đã dịch có tiếng Việt cho cả nghĩa ngắn, mọi định nghĩa và mọi câu ví dụ; không có bước nào gọi LLM. Mỗi bản dịch ghi tên dịch vụ đã tạo ra nó.
7a. Khi một dịch vụ chạm ngưỡng tháng hoặc trả lỗi hạn mức, pipeline chuyển sang dịch vụ còn hạn mức mà không mất từ; khi cả ba hết, job chuyển sang trạng thái "chờ hạn mức" và tự chạy tiếp khi sang tháng. Bộ đếm ký tự của từng dịch vụ hiện trên trang admin.
7b. Admin export bản dịch tiếng Việt của một gói ra CSV, sửa trong bảng tính, import lại. Chỉ dòng có thay đổi được cập nhật và được đánh dấu "đã duyệt"; chạy lại bước dịch không ghi đè dòng đã duyệt. Dòng sai định dạng bị báo kèm số dòng và không ghi dòng nào của file đó.
8. Đặt ngôn ngữ dịch là "Tiếng Việt" thì thẻ trên popup và widget hiện bản tiếng Việt kèm từ gốc; "Theo máy" dùng ngôn ngữ ưu tiên của macOS và rơi về bản gốc khi gói không có ngôn ngữ đó. Đổi cài đặt có hiệu lực mà không cần gửi lại thẻ.
9. Trang gói ghi nguồn dữ liệu và dịch vụ dịch đã dùng cùng giấy phép của chúng.

## Phương án

Có năm lựa chọn thiết kế. Hai lựa chọn đầu giữ như lần trước; ba lựa chọn sau phát sinh từ yêu cầu pipeline, trong đó mục 4 và 5 đã chốt theo trả lời của chủ dự án.

### 1. Đăng nhập cho app macOS

**Liên kết thiết bị qua web (khuyên dùng).** App mở trình duyệt tới web app; người dùng đăng nhập Clerk; Worker cấp một token thiết bị gắn với người dùng (lưu hash) và trả về app qua URL scheme `whatsup://link`. App giữ token trong Keychain và dùng như token client hiện nay. Web dùng JWT phiên Clerk, Worker kiểm qua JWKS. Phương án bỏ: nhúng SDK Clerk vào app Swift, vì JWT Clerk sống khoảng 60 giây và widget cùng sync nền phải làm mới liên tục.

### 2. Nơi chọn bản dịch để hiển thị

**Body chứa mọi bản dịch, client chọn (khuyên dùng).** Body `vocab` thêm `translations: { "vi": { "gloss": "…", "meanings": [{ "definition": "…", "examples": ["…"] }] } }`, song song với `meanings` gốc. Cài đặt `translation_lang` lưu ở server và đồng bộ xuống app. Đợt này chỉ có một ngôn ngữ đích nên body không phình.

### 3. Nơi chạy pipeline

**A. Bảng job trong Supabase, Worker xử lý theo lô (khuyên dùng).** Admin bấm nút trên web, Worker tạo job (`enrich` hoặc `translate:vi`) cho một gói. Cron sẵn có (`*/5 * * * *`) mỗi lần lấy một lô nhỏ từ đang chờ, gọi API ngoài, ghi kết quả và trạng thái từng từ. Nút "chạy tiếp ngay" trên web xử lý thêm một lô trong request để admin không phải chờ cron.

- Phụ thuộc nhiều nhất vào: mỗi lô chủ yếu là chờ API ngoài, phần CPU (parse JSON, kiểm `check_vocab`) nằm trong 10 ms.
- Hỏng trước khi: một lô cần CPU lớn (gói rất lớn mỗi lô, hoặc bước tách từ khỏi sách). Cách xử lý: giảm cỡ lô, và giữ bước sách ở CLI.
- Ca thứ hai (gói tiếng Nhật, hoặc ngôn ngữ đích thứ hai): thêm một hàm làm giàu cho ngôn ngữ gốc mới, hoặc chỉ tạo job `translate:ja`; bảng job, trạng thái từng từ và trang tiến độ giữ nguyên.

**B. GitHub Actions chạy CLI.** Web gọi `workflow_dispatch`; runner chạy pipeline bằng CLI Rust hiện có.

- Phụ thuộc nhiều nhất vào: phút miễn phí của GitHub Actions và bí mật lưu trong repo.
- Hỏng trước khi: admin cần thấy tiến độ từng từ trên web, hoặc chạy nhiều lần mỗi ngày; mỗi lần khởi động tốn khoảng một phút.

**C. CLI trên máy admin nhận job.** CLI chạy nền trên Mac, poll bảng job.

- Hỏng trước khi: máy admin tắt hoặc ngủ; job đứng mà không báo.

### 4. Dịch vụ dịch và cách xoay vòng (đã chốt)

Cả ba dịch vụ đều có gói miễn phí theo tháng: Azure Translator F0 2 triệu ký tự, Google Cloud Translation 500.000 ký tự (dạng tín dụng 10 USD, quá mức tính 20 USD mỗi triệu ký tự), DeepL API Free 500.000 ký tự. Tổng khoảng 3 triệu ký tự mỗi tháng, tức khoảng 6.000 từ mỗi tháng với ước tính 500 ký tự mỗi từ.

Thiết kế xoay vòng:

- Mỗi dịch vụ là một adapter nhỏ trong Worker với cùng một giao diện: nhận một lô câu tiếng Anh, trả về lô câu đã dịch.
- Bảng `translation_quota` giữ số ký tự đã gửi cho từng dịch vụ trong tháng hiện tại và ngưỡng an toàn (mặc định 95% hạn mức miễn phí). Bộ đếm cộng trước khi gọi, nên một lô lỗi không làm vượt ngưỡng.
- Mỗi lô chọn dịch vụ còn nhiều hạn mức nhất theo tỷ lệ (Azure trước vì hạn mức lớn nhất). Lỗi hạn mức (429, 456 của DeepL, 403 vượt quota) đánh dấu dịch vụ đó hết hạn mức tới đầu tháng sau; lỗi khác thử lại ở lô sau.
- Một từ luôn được dịch trọn bởi một dịch vụ (nghĩa ngắn, định nghĩa và ví dụ cùng một lần), để giọng văn trong một thẻ nhất quán. Trường `provider` lưu theo từ.

Phương án bỏ: dùng một dịch vụ duy nhất (đơn giản hơn, nhưng chỉ 500.000 đến 2 triệu ký tự mỗi tháng) và từ điển song ngữ Wiktionary cho nghĩa ngắn (dịch nghĩa đen, trái với lựa chọn của chủ dự án).

### 5. Dịch theo ngữ cảnh thay vì nghĩa đen

- Định nghĩa và câu ví dụ dịch nguyên câu, nên tự nhiên theo ngữ cảnh.
- Nghĩa ngắn là chỗ dễ thành nghĩa đen nhất, vì dịch một từ đứng riêng chỉ trả nghĩa phổ biến nhất. Cách đề xuất: gửi từ kèm ngữ cảnh của thẻ (câu ví dụ đầu tiên hoặc câu ngữ cảnh lấy từ sách) và lấy phần dịch tương ứng với từ. Azure có tham số trả về vị trí tương ứng (`includeAlignment`), nên lấy được đúng cụm từ tiếng Việt ứng với từ trong câu; khi từ không có câu nào thì rơi về dịch từ đứng riêng kèm từ loại.
- Cách lấy nghĩa ngắn phải được chọn bằng số đo: spike đầu plan dịch 20 từ của gói hiện có theo cả hai cách và chủ dự án chấm bằng mắt. Vòng export, sửa, import là lưới an toàn cho những từ máy vẫn dịch sai.

## Trade-offs

- A thêm một bảng job và logic chia lô vào Worker, đổi lại admin thấy tiến độ trên web và pipeline không phụ thuộc máy nào đang bật. B dùng lại CLI nguyên trạng nhưng tiến độ chỉ thấy qua log GitHub. C rẻ nhất nhưng không tin cậy cho một sản phẩm sẽ bán.
- Xoay vòng ba dịch vụ gấp khoảng sáu lần hạn mức so với chỉ dùng Google hoặc DeepL, đổi lại ba adapter, ba khoá API, ba tài khoản cần thẻ thanh toán để xác minh, và giọng dịch khác nhau giữa các từ trong cùng gói (vòng export, import để chuẩn hoá).
- Nghĩa ngắn theo ngữ cảnh chỉ làm được trọn vẹn với Azure (có alignment). Với Google và DeepL, nghĩa ngắn rơi về dịch từ kèm từ loại; nếu spike cho thấy khác biệt lớn thì nghĩa ngắn luôn ưu tiên Azure, còn câu thì xoay vòng cả ba.

## Better approaches

- Tách tín hiệu Realtime theo người dùng (giữ từ lần trước). Hiện khoá anon đọc mọi dòng `events`; với nhiều người dùng, app nào cũng nhận tín hiệu của mọi người. Cách sửa nhỏ nhất là thêm khoá kênh ngẫu nhiên theo người dùng vào `events` và để app lọc Realtime theo khoá đó, hoặc dùng Realtime Broadcast kênh riêng tư.
- Chuyển việc làm giàu từ CLI vào pipeline. Hiện CLI tra Free Dictionary API trên máy; nếu pipeline đã gọi API ngoài để dịch thì bước làm giàu đặt cùng chỗ sẽ cho admin một luồng duy nhất trên web. CLI chỉ còn việc tách từ khỏi sách rồi đẩy danh sách từ vào pipeline. Chi phí: viết lại phần ánh xạ Free Dictionary đang có trong CLI bằng mã chạy trong Worker (cùng crate `envelope`, nên phần kiểm giữ nguyên).
- Ghi giấy phép theo nguồn ngay từ đầu. Free Dictionary API lấy dữ liệu từ Wiktionary (CC BY-SA). Bán gói chứa dữ liệu CC BY-SA được phép nhưng phải ghi nguồn, và phần phái sinh phải giữ giấy phép share-alike, nên người mua được quyền chia sẻ lại. Đây là quyết định kinh doanh cần chốt trước khi bán, không phải trước khi làm pipeline; nhưng lưu nguồn theo từng từ ngay bây giờ thì sau này còn thay được nguồn.

## Hướng thiết kế đề xuất (tóm tắt cho plan)

- **Dữ liệu người dùng:** `users` (id Clerk, email, `translation_lang`, múi giờ, chu kỳ, bật tắt), `devices` (hash token, tên, lần dùng cuối, thu hồi), `user_packs`, `user_word_state` (`last_sent_at`, `known_at`). `items` và `events` thêm `user_id`; mọi endpoint client lọc theo người dùng của token.
- **Dữ liệu gói:** `language_packs` (tên, ngôn ngữ gốc, ngôn ngữ đích, trạng thái nháp hoặc phát hành, nguồn và giấy phép), `pack_words` (thay `vocab_words`; khoá `(pack_id, word)`; `entry` gốc; `translations` theo ngôn ngữ; trạng thái làm giàu và dịch từng ngôn ngữ kèm lỗi cuối), `pipeline_jobs` (gói, bước, ngôn ngữ, trạng thái, đếm tiến độ), `translation_quota` (dịch vụ, tháng, ký tự đã dùng, ngưỡng, hết hạn mức tới khi nào). `translations` của mỗi từ lưu theo ngôn ngữ và theo trường, kèm dịch vụ và cờ đã duyệt.
- **Pipeline:** ba bước. Nạp: admin dán hoặc tải lên danh sách từ (CLI vẫn đẩy được danh sách từ sách). Làm giàu: tra Free Dictionary API, kiểm `check_vocab`. Dịch: dịch nghĩa ngắn, định nghĩa và ví dụ sang ngôn ngữ đích, xoay vòng ba dịch vụ trong ngưỡng miễn phí. Duyệt: export CSV một dòng cho mỗi trường (từ, đường dẫn trường như `meanings[0].examples[1]`, bản gốc, bản dịch, dịch vụ, trạng thái), import lại để ghi bản đã sửa và đánh dấu đã duyệt. Mỗi bước chỉ xử lý từ chưa xong ở bước đó, nên chạy lại an toàn. Chỉ gói đã phát hành mới hiện cho người dùng.
- **Chọn từ cho một người dùng:** ứng viên là từ đã làm giàu thuộc các gói đang bật, trừ từ đã thuộc, trừ từ đã gửi trong ngày địa phương. Ưu tiên từ chưa từng gửi, rồi từ gửi lâu nhất; ngẫu nhiên trong nhóm ưu tiên. Không còn ứng viên thì trả `exhausted_today`.
- **Đã thuộc:** endpoint đánh dấu và bỏ đánh dấu; nút "Đã thuộc" trên thẻ `vocab` trong app và trên web.
- **Web app:** trang tĩnh trên Cloudflare với Clerk JS; mọi dữ liệu đi qua Worker Rust. Trang người dùng: gói, ngôn ngữ dịch, chu kỳ, từ đã thuộc, thiết bị. Trang admin: gói, pipeline và tiến độ, người dùng.
- **Chuyển đổi:** bản deploy hiện tại trở thành tài khoản admin; mục, sự kiện và bộ từ cũ gán cho admin và gói "English" (đã làm giàu, chờ dịch). Token client cũ thay bằng một token thiết bị của admin. Sao lưu cơ sở dữ liệu trước migration.

## Rủi ro còn lại

- Kiểm JWT Clerk (RS256 qua JWKS) trong Worker Rust chưa thử; cần một spike nhỏ đầu plan, cùng với một lô pipeline đo CPU.
- Điều khoản dùng thương mại và cách xử lý dữ liệu của gói miễn phí từng dịch vụ chưa kiểm (đặc biệt DeepL API Free: chưa tìm thấy điều khoản hiện hành). Phải đọc điều khoản trước khi đưa khoá vào pipeline; dịch vụ nào không cho dùng thương mại thì bỏ khỏi vòng xoay.
- Cả ba tài khoản cần thẻ thanh toán để mở gói miễn phí; bộ đếm phía mình là lớp chặn chính, nên nên đặt thêm cảnh báo ngân sách ở phía Google Cloud.
- Bản dịch của dữ liệu Wiktionary (định nghĩa và ví dụ gốc đến từ Free Dictionary API) vẫn là phần phái sinh CC BY-SA; lựa chọn dịch theo ngữ cảnh không thay đổi điều này.
- Chất lượng nghĩa ngắn theo ngữ cảnh chưa đo; spike 20 từ đầu plan quyết định cách lấy.
- `vocab_tick()` lặp qua người dùng tới hạn: chi phí tăng theo số người dùng; cần đo khi vượt vài chục người.

## Câu hỏi chưa giải quyết

Không còn câu hỏi chặn việc lập plan. Hai việc cần chủ dự án làm trước phase dịch: mở ba tài khoản dịch vụ (cần thẻ thanh toán) và xác nhận điều khoản dùng thương mại của từng gói miễn phí.

## Chia thành ba plan

Plan web app và plan pipeline chỉ gặp nhau ở dữ liệu gói. Vì vậy schema gói là một plan riêng chạy trước; khi plan đó xong, hai plan còn lại chạy song song.

**Plan schema gói (chạy trước).** Một migration tạo `language_packs` (tên, ngôn ngữ gốc, ngôn ngữ đích, trạng thái nháp hoặc phát hành, nguồn và giấy phép) và `pack_words` (khoá `(pack_id, word)`, `entry` gốc, `translations` theo ngôn ngữ và theo trường kèm dịch vụ và cờ đã duyệt, trạng thái làm giàu, trạng thái dịch theo ngôn ngữ, lỗi cuối). Migration chuyển `vocab_words` thành gói "English" đã phát hành và sửa `vocab_tick()` tối thiểu để đọc `pack_words` (chỉ từ đã làm giàu, thuộc gói đã phát hành), giữ hành vi gửi hiện tại. Hợp đồng ghi rõ cột nào do pipeline ghi và cột nào do phần gửi thẻ đọc. Sao lưu cơ sở dữ liệu trước khi chạy. Plan này xong khi migration đã lên database thật, `vocab_tick()` vẫn gửi thẻ như trước trên bản deploy, test SQL của `vocab_tick` đạt, và hợp đồng cột được ghi vào architecture.md mục 4.4. Hai plan sau chỉ bắt đầu sửa mã sau mốc này. Phần chuẩn bị của plan 2 không đụng mã (mở tài khoản dịch vụ, đọc điều khoản, dịch thử 20 từ) chạy được ngay, không phải chờ.

**Plan 1: web app và nhiều người dùng.** Clerk (chỉ Google) và vai trò admin; `users`, `devices` và luồng liên kết app qua `whatsup://link`; `items` và `events` theo người dùng; tách tín hiệu Realtime theo người dùng; `user_packs`, `user_word_state`, viết lại `vocab_tick()` theo người dùng với thuật toán không lặp trong ngày và từ đã thuộc; cài đặt `translation_lang`. Phía app: nút "Đã thuộc", trường tuỳ chọn `translations` trong envelope và cách chọn bản dịch khi hiển thị. Trang người dùng trên web và trang admin xem người dùng và gói. Tiêu chí 1 đến 5 và 8.

**Plan 2: hệ thống làm giàu và dịch.** Chạy trong một Worker riêng (`os-widget-pipeline`) với Cron Trigger riêng (gói miễn phí cho 5 trigger, hiện mới dùng 1), chỉ đọc và ghi Supabase. Nhờ vậy không đụng bộ định tuyến của Worker chính. Gồm `pipeline_jobs`, `translation_quota`, bước tra Free Dictionary API (chuyển từ CLI), ba adapter dịch và xoay vòng, nghĩa ngắn theo ngữ cảnh, export và import CSV. Admin điều khiển pipeline bằng CLI (tạo gói, nạp danh sách từ hoặc từ sách, chạy bước, xem tiến độ, export, import) qua API của Worker pipeline với một token admin riêng. Tiêu chí 6 (qua CLI), 7, 7a, 7b, 9.

**Điểm nối duy nhất còn lại.** Các trang pipeline trên web (tiêu chí 6 trên web) cần đăng nhập admin và khung web của plan 1. Đây là phase cuối của plan 2, chạy sau khi plan 1 xong; trang chỉ gọi lại API mà CLI đã dùng, nên không đổi logic pipeline. Kiểm đầu cuối tiêu chí 8 (thẻ hiện tiếng Việt thật) cũng nằm ở đây.

**Quy tắc tránh xung đột khi chạy song song.** Mỗi plan làm trong worktree riêng; migration của mỗi plan là file riêng có timestamp riêng và chỉ tạo hoặc sửa bảng của plan đó; không plan nào sửa cột của bảng gói ngoài hợp đồng đã chốt mà không báo plan kia.
