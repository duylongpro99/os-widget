# Answered decisions

## D1 · Giám sát M3–M5 · ANSWERED · 2026-11-24 14:11
Câu hỏi: Model cho session làm việc theo ba tầng (mạnh nhất: plan, review, debug; mặc định: cook; rẻ hơn: docs, trial)?
- A (đề xuất): mạnh nhất = fable, mặc định = opus, rẻ hơn = sonnet. M2 có 6 phase cook + 5 review; plan/review trên fable bắt lỗi thiết kế sớm, cook trên opus.
- B: cả ba tầng = opus. Đơn giản, chi phí đều, mất lợi thế fable cho plan/review.
- C: mạnh nhất = opus, mặc định = sonnet, rẻ hơn = haiku. Rẻ nhất; cook Swift/WidgetKit trên sonnet dễ phải làm lại vòng hai.
Chặn: mọi session (M3-plan, M4-plan)
Seen: [ ]
Answer: 2026-11-24 14:12 (dialog) opus/sonnet/haiku

## D2 · Giám sát M3–M5 · ANSWERED · 2026-11-24 14:11
Câu hỏi: Tối đa bao nhiêu session làm việc chạy song song?
- A (đề xuất): 3. Đủ cho M3-plan và M4-plan chạy cùng lúc, rồi cook M3 (widget) song song cook phần server của M4.
- B: 2. Chậm hơn khoảng một bước mỗi vòng, ít tải máy hơn.
- C: 4. Nhanh hơn nhưng M3 và M4 cùng sửa OSWidgetKit, dễ xung đột merge.
Chặn: mọi session
Seen: [ ]
Answer: 2026-11-24 14:12 (dialog) 3 (Recommended)

## D3 · Giám sát M3–M5 · ANSWERED · 2026-11-24 14:11
Câu hỏi: Sau mỗi milestone merge vào main, có push main lên origin không? (Repo không có CLAUDE.md ghi bước sau merge; main hiện khớp origin/main ở 2f7bf2e.)
- A (đề xuất): push main lên origin sau mỗi milestone đã nghiệm thu (M3, M4). Giống cách đóng M2.
- B: không push, tôi tự push khi muốn.
- C: push sau mỗi lần merge phase (thường xuyên hơn).
Chặn: bước sau merge của M3, M4
Seen: [ ]
Answer: 2026-11-24 14:12 (dialog) Push per milestone (Recommended)

## D4 · M4 Từ vựng (PRD §11.1, roadmap "Việc cần quyết định") · ANSWERED · 2026-11-24 14:11
Câu hỏi: Dùng API từ điển nào và sách ở định dạng gì để nạp bộ từ?
- A (đề xuất): Free Dictionary API (dictionaryapi.dev, miễn phí, không cần khoá, có phiên âm, audio, nghĩa, ví dụ, đồng nghĩa/trái nghĩa) + sách dạng text thuần (.txt) trước; EPUB để sau. Plan M4 vẫn kiểm độ đủ trường của API trên 20 từ mẫu trước khi cook.
- B: Free Dictionary API + EPUB ngay (cần thêm bước giải nén và bóc HTML, khoảng một phase nữa).
- C: Wiktionary REST API (đầy đủ hơn nhưng dữ liệu HTML, phải bóc tách nhiều) + .txt.
Chặn: M4-plan (phần ingest; phần view vocab và cron không chờ)
Seen: [ ]
Answer: 2026-11-24 14:12 (dialog) dictionaryapi.dev + .txt (Recommended)

## D5 · M4 Từ vựng · ANSWERED · 2026-11-24 14:20
Câu hỏi: Khi đã gửi hết bộ từ (vocab_when_exhausted), mặc định dừng hay quay vòng?
- A (đề xuất): quay vòng — xoá sent_at, không lặp lại từ vừa gửi. Đổi sau bằng một dòng SQL trong settings, không deploy.
- B: dừng — không gửi gì tới khi nạp thêm từ.
Chặn: M4 plan (giá trị mặc định trong migration settings)
Seen: [x]
Answer: 2026-11-24 14:24 (file) A

## D6 · M4 Từ vựng · ANSWERED · 2026-11-24 14:20
Câu hỏi: Sách .txt đầu tiên và danh sách từ đầu tiên để nạp?
- A (đề xuất): sách Project Gutenberg UTF-8 để ngoài repo, mặc định "Pride and Prejudice" (#1342), tối đa 50 từ; danh sách cho API = 17 từ mẫu đã đủ trường (trong 20 từ kiểm) + danh sách riêng của bạn nếu có.
- B: bạn chỉ định sách và/hoặc danh sách từ khác (ghi vào Answer).
Chặn: M4 nghiệm thu tiêu chí 2, 3
Seen: [x]
Answer: 2026-11-24 14:24 (file) A

## D7 · M4 Từ vựng · ANSWERED · 2026-11-24 14:20
Câu hỏi: Mục vocab gửi theo chu kỳ có priority gì?
- A (đề xuất): normal — mỗi lần gửi (mặc định 1 giờ) mở popup; có thể tắt popup riêng cho vocab bằng cài đặt theo loại đã có ở M2. Lưu ở settings.vocab_priority, đổi không cần deploy.
- B: low — không bao giờ tự mở popup, chỉ vào danh sách, widget và dấu báo.
Chặn: M4 plan (giá trị mặc định trong settings)
Seen: [x]
Answer: 2026-11-24 14:24 (file) A

## D8 · M4 Từ vựng · ANSWERED · 2026-11-24 14:20
Câu hỏi: Mục vocab tồn tại bao lâu (ttl)?
- A (đề xuất): 1 ngày (86400 s) — với chu kỳ 1 giờ, danh sách giữ tối đa ~24 thẻ từ. Lưu ở settings.vocab_item_ttl_seconds.
- B: 7 ngày (mặc định chung) — tới ~168 thẻ từ trong danh sách.
- C: 1 giờ — chỉ thẻ mới nhất còn lại.
Chặn: M4 plan (giá trị mặc định trong settings)
Seen: [x]
Answer: 2026-11-24 14:24 (file) A

## D9 · M3 Widget · ANSWERED · 2026-11-24 14:23
Câu hỏi: Ngưỡng "số lần làm mới widget trong một ngày dùng thật" để M3 đạt? (B chỉ đo reload khi app foreground; ngân sách nền ước lượng không chính thức 40–70 lần/ngày.)
- A (đề xuất): trong 24 giờ, app yêu cầu reload ≤ 40 lần, không hai lần cách nhau < 5 s, ≥ 95% yêu cầu có timeline chạy trong 5 s. Vượt 40 thì ghi số đo và đề xuất, không tự sửa.
- B: ≤ 70 lần (mức cao của ước lượng), còn lại như A.
- C: chỉ ghi số đo, không đặt ngưỡng đạt/trượt.
Chặn: M3 phase 3 (ngưỡng trong script đếm), phase 6
Seen: [x]
Answer: 2026-11-24 14:24 (file) A

## D10 · M3 Widget · ANSWERED · 2026-11-24 14:23
Câu hỏi: Cho phép cài lại OSWidget (thay bản M2 trong /Applications, nay có widget nhúng) trước ngày kiểm A ngày 8 (2026-11-30)? Cài lại đặt lại "đồng hồ 7 ngày" của riêng OSWidget.
- A (đề xuất): được. Kết luận A lấy từ WidgetProbe (không bị đụng). Ghi ngày cài mới để lần kiểm sau đếm từ ngày đó.
- B: không, chờ sau 2026-11-30 mới cài (M3 phase 6 dừng tới ngày đó).
Chặn: M3 phase 6
Seen: [x]
Answer: 2026-11-24 14:24 (file) A

## D11 · M3 Widget · ANSWERED · 2026-11-24 14:23
Câu hỏi: Đóng M3 có phải chờ đủ 24 giờ đếm reload dùng thật không?
- A (đề xuất): có — là một điều kiện hoàn thành của roadmap. Bắt đầu đếm ngay sau khi cài ở phase 6, song song các kiểm khác; trong 24 giờ bạn dùng máy bình thường, để widget trên desktop, cho máy ngủ qua đêm.
- B: không — đóng M3 sau khi kiểm chức năng, ghi số đếm 24 giờ vào follow-up.
Chặn: đóng M3
Seen: [x]
Answer: 2026-11-24 14:24 (file) A

## D12 · M4 Từ vựng · ANSWERED · 2026-11-24 14:27
Câu hỏi: Docker trên máy đang trả lỗi 500 (`docker info`), nên chưa chạy được Supabase cục bộ để test migration của M4 phase 2. Xử lý thế nào?
- A (đề xuất): bạn mở lại hoặc khởi động lại Docker Desktop, rồi trả lời "xong"; supervisor kiểm `docker info` và mở cook phase 2.
- B: cho supervisor tự chạy `open -a Docker` (chỉ mở app, không đổi cấu hình).
- C: bỏ test pgTAP cục bộ; phase 2 chỉ kiểm SQL bằng review và kiểm thật sau khi đẩy migration ở phase 7 (rủi ro: lỗi SQL lộ ra trên Supabase thật).
Chặn: M4 phase 2 (và phase 4, 7 phụ thuộc nó)
Seen: [x]
Answer: 2026-11-24 14:38 (file) xong

## D13 · M4 Từ vựng · ANSWERED · 2026-11-24 14:45
Câu hỏi: Sau D12 "xong", Docker vẫn chưa chạy: `docker info` (context desktop-linux) treo quá 2 phút hoặc trả lỗi 500; context orbstack không có socket. M4 phase 2 (test migration bằng Supabase cục bộ) vẫn bị chặn. Xử lý thế nào?
- A (đề xuất): bạn thoát hẳn Docker Desktop (Quit trên thanh menu), mở lại, đợi biểu tượng báo "running", thử `docker info` trong terminal rồi trả lời "xong". Nếu vẫn lỗi: Troubleshoot > Restart (không chọn Reset/Clean, vì xoá image và volume).
- B: cho supervisor tự chạy `osascript -e 'quit app "Docker"'` rồi `open -a Docker` (chỉ khởi động lại app, không đổi cấu hình, không xoá dữ liệu).
- C: bỏ test pgTAP cục bộ; phase 2 chỉ kiểm SQL bằng review, kiểm thật sau khi đẩy migration ở phase 7 (rủi ro: lỗi SQL lộ ra trên Supabase thật).
Chặn: M4 phase 2 (và phase 4, 7 phụ thuộc nó)
Seen: [x]
Answer: 2026-11-24 14:59 (file) xong

## D14 · M3 Widget · ANSWERED · 2026-11-24 14:55
Câu hỏi: Phase 1–5 của widget đã merge vào main. Phase 6 (nghiệm thu) cần làm những việc chạm tới đồ thật:
(a) build Release có ký và cài đè /Applications/OSWidget.app (D10 đã cho cài lại);
(b) script acceptance-widget.sh dùng token publish và token client (đọc từ biến môi trường, không in ra) để gửi mục thử ttl 3600 lên Worker thật, rồi xoá chúng khi xong;
(c) bạn thêm widget cỡ vừa và cỡ lớn lên desktop, bấm nút trên widget khi script yêu cầu, tắt/bật Wi-Fi một lần, và làm checklist 8 mục (mục 7 cần qua một đêm);
(d) chạy `log stream` nền 24 giờ ghi ra file ngoài repo để đếm reload theo D9.
Bạn muốn chạy khi nào?
- A (đề xuất): chạy ngay bây giờ. Session phase 6 (opus) build, cài, viết script, rồi gọi bạn qua sổ chờ ở từng bước cần tay. Mốc 24 giờ bắt đầu khi bạn đã thêm widget.
- B: chạy vào giờ khác do bạn hẹn (ghi giờ trong câu trả lời); tới giờ đó supervisor mới mở session.
- C: chỉ cho build, cài và đếm 24 giờ; chưa gửi mục thử lên server thật (các mục 2/read/delete/offline/reload chờ một lần sau).
Chặn: M3 phase 6, đóng M3, push main theo D3
Seen: [x]
Answer: 2026-11-24 15:00 (file) A

## D15 · M3 Widget · ANSWERED · 2026-11-24 15:03
Câu hỏi: Bước tay của nghiệm thu M3. OSWidget mới đã cài lúc 15:02:17 (commit 641deb2, chữ ký và entitlement đạt). Nhờ bạn: chuột phải lên desktop → Edit Widgets → tìm "OS Widget" → kéo 1 widget cỡ vừa và 1 widget cỡ lớn ra desktop → Done. Mốc đếm 24 giờ bắt đầu từ lúc này.
- A: "đã thêm" (kèm ghi chú nếu thấy gì lạ, ví dụ chữ tràn ở cỡ vừa).
- B: chưa thêm được (ghi lý do, ví dụ không thấy OS Widget trong danh sách).
Chặn: M3 phase 6 (nghiệm thu, mốc đếm 24 giờ)
Seen: [x]
Answer: 2026-11-24 15:30 (file) đã thêm

## D16 · M4 Từ vựng · ANSWERED · 2026-11-24 15:07
Câu hỏi: Khi phase 2 (migration) và phase 4 (Worker) đã merge, phase 7 cần chạm vào hệ thống thật. Bạn cho phép những bước nào để một session làm (token và chuỗi kết nối lấy từ Keychain hoặc biến môi trường, không in ra)?
G1: sao lưu DB thật (`supabase db dump --linked` ra file ngoài repo) rồi `supabase db push` migration vocab (chỉ thêm 2 bảng, 2 hàm).
G2: `wrangler deploy` Worker mới có Cron Trigger */5, rồi chạy lại acceptance-server.sh; đo CPU cron bằng `wrangler tail` 1 giờ.
G3: nạp từ thật: 17 từ mẫu bằng `ingest words`, rồi tối đa 50 từ "Pride and Prejudice" (xem --dry-run trước). Từ lúc này thẻ từ vựng thật bắt đầu tới máy bạn, mặc định 60 phút một thẻ, priority normal (popup có thể tự mở).
G4: đổi tạm `vocab_interval_minutes` trên DB thật thành 5 rồi 15 phút để kiểm tiêu chí 4 (khoảng 35 phút, nhiều thẻ hơn bình thường; trong lúc kiểm đặt priority low để không bật popup), rồi trả lại giá trị cũ.
G5 (chỉ khi cron bị chặn vì CPU): chuyển sang pg_cron bằng một migration mới và deploy lại.
- A (đề xuất): cho phép G1–G4 theo đúng thứ tự trên khi code đã merge; G5 hỏi lại nếu cần.
- B: cho phép G1, G2; dừng trước G3 để bạn xem --dry-run danh sách từ rồi mới nạp.
- C: chưa cho bước live nào; dừng M4 ở code đã merge.
Chặn: M4 phase 7 và 10 (nghiệm thu server, đóng M4)
Seen: [x]
Answer: 2026-11-24 15:30 (file) A

## D17 · M3 Widget · ANSWERED · 2026-11-24 15:32
Câu hỏi: Nghiệm thu widget, kiểm 2. Mục "top 5 m3-20261124T152920-36441" có đang nằm TRÊN CÙNG ở cả widget cỡ vừa, widget cỡ lớn và ở đầu danh sách mục (popup thanh menu) không? Log đo được 5 lần cập nhật, trễ lớn nhất 101–251 ms. Sau khi trả lời: khi thấy mục "read m3-20261124T152920-36441" trên widget thì bấm dấu tích một lần; khi thấy "delete m3-…" thì bấm thùng rác một lần.
- A: có
- B: không (ghi chỗ nào sai)
Chặn: M3 phase 6 (script nghiệm thu đang chờ)
Seen: [x]
Answer: 2026-11-24 15:36 (file) A

## D18 · M3 Widget · ANSWERED · 2026-11-24 15:46
Câu hỏi: Nghiệm thu widget, kiểm "read". Từ 15:36 đến 15:46, log không có lần bấm nút nào từ widget, và mục 'read m3-20261124T152920-36441' vẫn chưa được đánh dấu đã đọc trên server. Bạn đã bấm dấu tích trên mục 'read m3-…' NGAY TRONG WIDGET (không phải trong popup thanh menu) chưa? Nếu đã bấm: khoảng mấy giờ, và widget phản ứng thế nào? Đồng thời, nếu được, bấm THÙNG RÁC trên mục 'delete m3-20261124T152920-36441' trong widget trước khoảng 15:56 rồi ghi lại phản ứng.
- A: đã bấm lúc <giờ>, widget không có phản ứng gì
- B: đã bấm lúc <giờ>, widget có phản ứng: <mục mờ đi / mở app / khác>
- C: chưa bấm (sẽ bấm bây giờ)
Chặn: M3 phase 6 (nghiệm thu nút trong widget; nếu nút không chạy thì có thể phải dừng và chẩn đoán theo plan)
Seen: [x]
Answer: 2026-11-24 16:09 (file) B

## D19 · M3 Widget · ANSWERED · 2026-11-24 15:59
Câu hỏi: Thử lại nút "read". Trên widget (cỡ vừa hoặc lớn), mục mới "read m3-20261124T155933-67053" đang nằm trên cùng. Nhờ bạn bấm MỘT LẦN biểu tượng DẤU TÍCH (hình tròn có dấu tích, ở cuối hàng, cạnh thùng rác) trên mục đó, ngay trong widget, trước khoảng 16:15, rồi ghi lại giờ bấm và phản ứng của widget.
- A: đã bấm lúc HH:MM, widget không có phản ứng gì
- B: đã bấm lúc HH:MM, mục mờ đi hoặc biến mất
- C: đã bấm lúc HH:MM, có phản ứng khác: <mô tả>
Chặn: M3 phase 6 (nghiệm thu nút trong widget)
Seen: [x]
Answer: 2026-11-24 16:09 (file) B

## D20 · M3 Widget · ANSWERED · 2026-11-24 16:10
Câu hỏi: Kiểm nút xoá. Trên widget, mục "delete m3-20261124T161004-75857" đang nằm trên cùng. Nhờ bạn bấm MỘT LẦN biểu tượng THÙNG RÁC ở cuối hàng của mục đó, ngay trong widget, trước khoảng 16:25. Sau khi bấm, mục có biến mất khỏi cả widget cỡ vừa, widget cỡ lớn và danh sách mục (popup thanh menu) không?
- A: đã bấm, mục biến mất ở cả ba chỗ
- B: đã bấm, mục vẫn còn ở <chỗ nào>
Chặn: M3 phase 6 (nghiệm thu nút trong widget)
Seen: [x]
Answer: 2026-11-24 16:11 (file) A

## D21 · M3 Widget · ANSWERED · 2026-11-24 16:25
Câu hỏi: Thử lại nút xoá TRÊN WIDGET. Lần trước mục bị xoá qua danh sách trong app, không qua widget. Trước tiên ĐÓNG danh sách mục của app (bấm lại icon thanh menu để popup đóng). Sau đó, trên widget ở desktop (cỡ vừa hoặc lớn), bấm MỘT LẦN biểu tượng THÙNG RÁC ở cuối hàng của mục "delete m3-20261124T162520-87225", trước khoảng 16:40. Mục có biến mất khỏi cả hai widget và khỏi danh sách không?
- A: đã bấm trên widget, mục biến mất ở cả ba chỗ
- B: đã bấm trên widget, mục vẫn còn ở <chỗ nào>
Chặn: M3 phase 6 (nghiệm thu nút trong widget)
Seen: [x]
Answer: 2026-11-24 16:28 (file) A

## D22 · M3 Widget · ANSWERED · 2026-11-24 16:28
Câu hỏi: Checklist nghiệm thu widget, mục 1–6. Đã lên 7 mục thử; mới nhất ở trên cùng: "vocab m3-20261124T162821-90618", "generic m3-…", "note m3-…", rồi "filler 4..1 m3-…". Làm theo thứ tự, mỗi câu trả lời có/không (kèm ghi chú nếu có):
C1. Widget cỡ vừa hiện 3 hàng, cỡ lớn hiện 6 hàng, mục "vocab …" ở trên cùng; số chưa đọc ở đầu widget (7) khớp với số trên icon thanh menu?
C2. Ba hàng vocab / generic / note hiện gọn, không tràn chữ ở cả hai cỡ (hàng vocab hiện tiêu đề và tóm tắt)? Riêng cỡ vừa: hàng đầu có bị chật hoặc tràn không?
C3. Bấm DẤU TÍCH trên WIDGET ở hàng "note m3-20261124T162821-90618". Hàng đó có mờ đi và mất dấu tích, còn các hàng chưa đọc khác vẫn có dấu tích?
C4. Thoát app OS Widget (icon thanh menu → Quit). Khi app đã thoát, bấm DẤU TÍCH trên WIDGET ở hàng "generic m3-20261124T162821-90618". Widget có cập nhật ngay (hàng mờ đi) không? Sau đó MỞ LẠI app (/Applications/OSWidget.app).
C5. Bấm vào THÂN một hàng trong widget (không bấm nút): không có gì xảy ra?
C6. System Settings → Appearance: chuyển Light rồi Dark: cả hai widget đều đọc rõ được?
- A: cả 6 câu đều "có" (và C2: cỡ vừa không tràn)
- B: ghi từng câu, ví dụ "C1 có, C2 không: hàng đầu cỡ vừa tràn, C3 có, …"
Chặn: M3 phase 6 (checklist nghiệm thu)
Seen: [x]
Answer: 2026-11-24 16:30 (file) A

## D23 · M3 Widget · ANSWERED · 2026-11-24 16:30
Câu hỏi: Làm lại C3 và C4 của checklist. D22 trả lời "A", nhưng log và server chưa thấy hai thao tác này: sau 16:28:30 không có lần bấm nút nào từ widget, cả 7 mục vẫn chưa đọc trên server, và app OS Widget vẫn chạy liên tục từ 15:02 (chưa Quit lần nào). Nhờ bạn làm đúng hai bước sau:
C3: bấm DẤU TÍCH ngay trên WIDGET ở desktop (không phải trong danh sách hay popup), ở hàng "note m3-20261124T162821-90618". Hàng đó có mờ đi và mất dấu tích không?
C4: sau đó Quit app OS Widget từ icon thanh menu (icon biến mất khỏi thanh menu). Khi app đã thoát, bấm DẤU TÍCH trên WIDGET ở hàng "generic m3-20261124T162821-90618". Widget có cập nhật ngay (hàng mờ đi) không? Sau đó mở lại /Applications/OSWidget.app.
- A: đã làm cả hai; C3 có, C4 có
- B: đã làm; ghi kết quả từng câu, ví dụ "C3 có, C4 không: hàng không mờ"
Chặn: M3 phase 6 (checklist nghiệm thu)
Seen: [x]
Answer: 2026-11-24 16:32 (file) A

## D24 · M3 Widget · ANSWERED · 2026-11-24 16:42
Câu hỏi: Checklist mục 8 (thanh menu vẫn chạy đúng như M2). Trả lời hai câu:
M1. Lúc khoảng 16:41, có popup hiện lên với tiêu đề "popup m2-20261124T164122-1569" không?
M6. Mở danh sách mục bằng icon thanh menu. Thẻ "vocab m2-20261124T164122-1569" có hiện đúng, không lỗi không? Ghi lại thẻ hiện gì: tóm tắt "title and summary must show", hay từ / phiên âm.
- A: M1 có; M6 có, thẻ hiện <ghi lại thấy gì>
- B: ghi kết quả từng câu nếu có câu "không"
Chặn: M3 phase 6 (checklist nghiệm thu)
Seen: [x]
Answer: 2026-11-24 16:48 (file) A + title and summary must show

## D25 · M3 Widget · ANSWERED · 2026-11-24 17:02
Câu hỏi: Kiểm offline. Làm liền một mạch, không cần chờ ai giữa chừng: 1) Tắt Wi-Fi (và cả Ethernet hoặc tethering nếu có). 2) Bấm MỘT LẦN dấu tích trên hàng "offline m3-20261124T170225-12612" NGAY TRÊN WIDGET ở desktop (không phải trong danh sách). 3) Chờ 10 giây. 4) Bật lại Wi-Fi. Khi bấm lúc đang offline, hàng đó có mờ đi ngay không?
- A: xong; hàng mờ đi ngay khi bấm
- B: xong; hàng không mờ đi (ghi ghi chú nếu có)
Chặn: M3 phase 6 (kiểm offline)
Seen: [x]
Answer: 2026-11-24 17:15 (file) bỏ

## D26 · M3 Widget · ANSWERED · 2026-11-24 17:12
Câu hỏi: Lượt kiểm offline ở D25 đã hết giờ lúc 17:12 (mạng không tắt, không có lần bấm nào) và mục thử đã bị xoá, nên bạn không cần làm D25 nữa (trả lời D25 là "bỏ"). Khi nào bạn ngồi trước máy và làm được ngay 4 bước (tắt Wi-Fi, bấm dấu tích trên mục mới trong widget, chờ 10 giây, bật Wi-Fi), hãy trả lời câu này. Session sẽ đăng mục mới trong khoảng 10 giây, tôi báo tiêu đề, và script chờ 15 phút.
- A: sẵn sàng ngay bây giờ
- B: để sau, lúc <giờ>
- C: bỏ kiểm offline lần này (ghi vào báo cáo là chưa kiểm)
Chặn: M3 phase 6 (kiểm offline; các bước khác đã xong)
Seen: [x]
Answer: 2026-11-24 17:15 (file) A

## D27 · M3 Widget · ANSWERED · 2026-11-24 17:15
Câu hỏi: Kiểm offline, làm NGAY (script chờ tới khoảng 17:31): 1) Tắt Wi-Fi. 2) Bấm MỘT LẦN dấu tích trên hàng "offline m3-20261124T171511-21639" NGAY TRÊN WIDGET. 3) Chờ 10 giây. 4) Bật lại Wi-Fi. Hàng đó có mờ đi ngay khi bấm lúc đang offline không?
- A: xong; hàng mờ đi ngay
- B: xong; hàng không mờ đi
Chặn: M3 phase 6 (kiểm offline)
Seen: [x]
Answer: 2026-11-24 17:16 (file) A

## D28 · Chung · ANSWERED · 2026-11-24 17:17
Câu hỏi: Trong thư mục tạm của máy ($TMPDIR) còn hai thư mục cũ do các session trước để lại, không thuộc session nào đang chạy. tmp.zgy5yrxwfk (tạo lúc 08:46 hôm nay, lúc nghiệm thu M2) có file "client" 87 byte, quyền 600; nhiều khả năng đây là header chứa token client, tôi không mở xem. tmp.5oWc62RIeA (14:37) có err.txt, out.json và words.txt của lần thử ingest từ; không có token. Có xoá hai thư mục này không?
- A (đề xuất): xoá cả hai (rm -rf, không in nội dung)
- B: chỉ xoá tmp.zgy5yrxwfk (thư mục có thể chứa token)
- C: giữ nguyên
Chặn: không chặn mục nào; chỉ là dọn dẹp bảo mật
Seen: [ ]
Answer: 2026-11-24 17:17 (dialog) A: xoá cả hai (Recommended)

## D29 · M3 Widget · ANSWERED · 2026-11-26 22:03
Câu hỏi: Kết quả đếm 24 giờ (24/11 15:28:48 đến 25/11 15:28:48) là 45 lần widget tải lại, vượt ngưỡng 40 của D9. Cả 45 lần đều rơi vào phần nghiệm thu chiều 24/11 (15:29–17:17: mục thử, 5 lần bấm nút, dọn dẹp). Phần dùng thật có 0 lần, vì khi đó chưa có thẻ nào được gửi tới máy. Hai điều kiện còn lại đều đạt: không có hai lần nào cách nhau dưới 5 giây (gần nhất là 5006 ms), và 100% có timeline trong 5 giây. Như vậy số 45 chưa đo được mức dùng thật. Xử lý thế nào?
- A (đề xuất): tính D9 trên một ngày dùng thật. Từ đêm nay cron gửi một thẻ từ vựng mỗi giờ (khoảng 24 thẻ một ngày), và tôi đếm lại 24 giờ, bắt đầu sau khi kiểm G4 kết thúc (khoảng 23:00 ngày 26/11) tới khoảng 23:00 ngày 27/11, không chạy nghiệm thu nào trong cửa sổ đó. Đạt khi ≤ 40 lần. M3 đóng muộn thêm khoảng 1 ngày.
- B: chấp nhận M3 với số hiện có (phần dùng thật 0 lần, các quy tắc gộp đạt), ghi rõ trong báo cáo rằng ngân sách dùng thật chưa được đo.
- C: giữ FAIL; đổi chính sách reload trước khi đếm lại.
Chặn: đóng M3 (merge phase 6, push)
Seen: [x]
Answer: 2026-11-26 22:04 (file) A, nhưng tính khoảng nửa ngày thôi

## D30 · M3 Widget · ANSWERED · 2026-11-26 22:04
Câu hỏi: Theo D29, tôi sẽ đếm lại khoảng 12 giờ dùng thật, từ lúc kiểm G4 của từ vựng kết thúc (khoảng 23:00 ngày 26/11) đến khoảng 11:00 ngày 27/11. Trong khoảng đó cron gửi khoảng 12 thẻ, mỗi giờ một thẻ, và máy sẽ ngủ phần lớn ban đêm. Ngưỡng cho cửa sổ 12 giờ là bao nhiêu?
- A (đề xuất): tối đa 20 lần, tức một nửa của 40 trong 24 giờ; hai điều kiện kia giữ nguyên (không có hai lần cách nhau dưới 5 giây, ít nhất 95% có timeline trong 5 giây)
- B: vẫn tối đa 40 lần
- C: khác (ghi số)
Chặn: đóng M3 (kết luận đếm lại)
Seen: [x]
Answer: 2026-11-26 22:05 (file) A

## D31 · M4 Từ vựng · ANSWERED · 2026-11-27 21:56
Câu hỏi: App OSWidget vừa được cài lại lúc 21:53:57 (để có bố cục thẻ từ vựng trên widget). Nhờ bạn: (1) nhìn desktop xem widget "OS Widget" cỡ vừa và cỡ lớn còn không; nếu mất, thêm lại: chuột phải desktop > Edit Widgets > OS Widget, thêm Medium và Large; (2) ngồi trước máy, tắt chế độ yên lặng (Focus/Do Not Disturb) nếu đang bật, đóng danh sách mục. Khi bạn trả lời "sẵn sàng", session publish ngay một thẻ thử "ubiquitous" (popup tự mở 30 giây) rồi gửi câu kiểm kế tiếp.
- A (đề xuất): widget còn (medium, large), sẵn sàng
- B: widget đã thêm lại (medium, large), sẵn sàng
- C: chưa sẵn sàng / khác (ghi rõ)
Chặn: kiểm tay PRD §10.5 của M4 (phase 10)
Seen: [x]
Answer: 2026-11-27 21:58 (file) A

## D32 · M4 Từ vựng · ANSWERED · 2026-11-27 21:59
Câu hỏi: Thẻ thử "ubiquitous" đã gửi lúc 21:59:11, popup hiện 21:59:15. Popup tự đóng sau 30 giây; nếu đã đóng, bấm icon trên thanh menu để mở danh sách và kiểm (a) trên thẻ trong danh sách. (a) Thẻ có đủ: từ, phiên âm /juːˈbɪk.wɪ.təs/, từ loại "adjective", 2 nghĩa đánh số mỗi nghĩa 1 ví dụ, câu ngữ cảnh "Acceptance check: coffee shops…", "Đồng nghĩa: omnipresent, pervasive, universal", "Trái nghĩa: rare, scarce", và nút loa? (b) Bấm nút loa: có nghe tiếng đọc "ubiquitous" không, và thẻ vẫn còn dấu chưa đọc không? (c) Trong danh sách, thẻ giống như trên; bấm nút loa lần nữa: có nghe không?
- A (đề xuất nếu đúng): a đủ / b nghe, vẫn chưa đọc / c giống, nghe
- B: khác (ghi rõ phần nào sai hoặc trường nào thiếu)
Chặn: kiểm tay PRD §10.5 của M4 (phase 10)
Seen: [x]
Answer: 2026-11-27 22:01 (file) A

## D33 · M4 Từ vựng · ANSWERED · 2026-11-27 22:01
Câu hỏi: Log xác nhận câu trước (4 lần phát bằng file âm thanh, thẻ vẫn chưa đọc), nhưng popup đã tự đóng trước khi bạn bấm, nên lần này cần bấm ngay trên popup. (a) Nhìn widget trên desktop, hàng trên cùng là "ubiquitous". Ở cỡ vừa hàng đó hiện gì (từ, phiên âm, "adjective", nghĩa đầu)? Ở cỡ lớn có thêm gì (ví dụ, đồng nghĩa, câu ngữ cảnh)? Có chữ nào bị cắt khó đọc không? Có nút loa trên widget không (thiết kế là không có)? (b) Khi bạn trả lời, session gửi thẻ "meander" (không có file âm thanh). Popup mở thì rê chuột vào popup để nó không đóng, bấm nút loa ngay trên popup, và cho biết có nghe giọng đọc của hệ thống đọc "meander" không. Trả lời câu (b) sau, ở câu hỏi kế tiếp hoặc ghi luôn vào đây sau khi nghe.
- A (đề xuất nếu đúng): vừa: từ, phiên âm, từ loại, nghĩa đầu, đọc rõ; lớn: thêm các dòng chi tiết, đọc rõ; không có loa; sẵn sàng cho "meander"
- B: khác (ghi rõ cỡ vừa và cỡ lớn hiện gì, chữ nào bị cắt), sẵn sàng cho "meander"
Chặn: kiểm tay PRD §10.5 và bố cục widget của M4 (phase 10)
Seen: [x]
Answer: 2026-11-27 22:02 (file) A

## D34 · M4 Từ vựng · ANSWERED · 2026-11-27 22:03
Câu hỏi: Thẻ "meander" (không có file âm thanh) đã gửi lúc 22:02:57, popup hiện 22:03:01. Khi bạn bấm nút loa ngay trên popup, có nghe giọng đọc của hệ thống đọc "meander" không?
- A (đề xuất nếu đúng): nghe trên popup
- B: không nghe
- C: popup đã đóng trước khi bấm
Chặn: kiểm tay PRD §10.5 của M4 (phase 10)
Seen: [ ]
Answer: 2026-11-27 22:04 (chat) A

## D36 · M4 Từ vựng · ANSWERED · 2026-11-27 22:06
Câu hỏi: Script kiểm thanh menu (acceptance-menu-bar.sh 1) vừa gửi một mục thử. Khoảng 22:05:5x bạn có thấy một popup có tiêu đề "popup m2-20261127T220549-99386" không? (Log ghi popup đã hiện sau 549 ms; script đang chờ câu trả lời.)
- A: có
- B: không
Chặn: kiểm thanh menu sau khi cài lại app (phase 10 của M4)
Seen: [x]
Answer: 2026-11-27 22:06 (file) a

## D35 · M4 Từ vựng · ANSWERED · 2026-11-27 22:05
Câu hỏi: Log cho thấy cả hai lần thử bạn đều bấm loa trong danh sách, không phải trên popup. Popup "meander" tự đóng lúc 22:03:31 khi chưa có lần bấm nào; lần bấm đọc bằng giọng hệ thống là lúc 22:04:44, khi danh sách đang mở. Popup và danh sách dùng cùng một view thẻ, nên tiếng đã được chứng minh; chỉ còn việc "bấm trên popup" chưa có trong log. Thẻ từ vựng thật kế tiếp do cron gửi sẽ tới khoảng 22:40 và mở popup. Ngoài ra, link âm thanh của dictionaryapi.dev hiện trả lỗi 403, nên thẻ thật sẽ đọc bằng giọng hệ thống (đúng thiết kế dự phòng). Làm thế nào?
- A (đề xuất): khoảng 22:40, khi popup thẻ thật mở, rê chuột vào popup (để nó không tự đóng) rồi bấm nút loa trên popup; trả lời "nghe" hoặc "không nghe". Việc này chứng minh luôn cả "thẻ thật từ cron" lẫn "bấm trên popup". M4 đóng muộn khoảng 40 phút.
- B: đóng phase 10 không cần lần này; báo cáo ghi rõ "bấm trên popup chưa có trong log, view giống danh sách đã kiểm".
Chặn: đóng M4 (phase 10)
Seen: [x]
Answer: 2026-11-27 22:06 (file) B

## D37 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:19
Câu hỏi: Khi nào có Mac mini để cài app, và nối tới nó bằng cách nào? Việc cài Mac mini (phase 7) chỉ bắt đầu sau lần kiểm thử nghiệm A ngày 8 (2026-11-30), vì kết quả đó chọn cách ký và cài. Mọi kiểm trên hai máy (phase 11) và tuần theo dõi chính thức (phase 13) chờ Mac mini.
- A (đề xuất): sau 2026-11-30; Mac mini chạy macOS 26 + Xcode, đăng nhập cùng Apple ID (Team 22LZWPB3XL), bật SSH với khoá của MacBook, cài Rust để có CLI os-widget
- B: Mac mini có sẵn ngay, cách nối khác (ghi rõ)
- C: chưa biết ngày (ghi rõ); các phase không cần Mac mini vẫn chạy trước
Chặn: phase 7, 10 (cách nối), 11, 13 của M5
Seen: [x]
Answer: 2026-11-27 22:24 (file) bỏ mac mini check ra khỏi kế hoạch

## D38 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:19
Câu hỏi: Nhóm agent blog (repo cris_blog) gửi thông báo tới widget vào lúc nào? Việc này sửa repo cris_blog và thêm một secret GitHub (bước cần bạn duyệt).
- A (đề xuất): khi GitHub App mở PR bài mới (nhánh agent/post/<slug>), workflow gửi một thông báo source "cris-blog", link tới PR, dedupe "blog:<slug>:pr", token publish lưu trong secret OS_WIDGET_PUBLISH_TOKEN của repo
- B: lúc khác (ví dụ khi bài được merge/đăng; ghi rõ)
- C: chưa tích hợp blog trong M5
Chặn: phase 8 của M5
Seen: [x]
Answer: 2026-11-27 22:24 (file) A

## D39 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:19
Câu hỏi: Hermes gửi gì tới widget, và qua đường nào? Việc này sửa cấu hình trong ~/.hermes (bước cần bạn duyệt).
- A (đề xuất): Hermes vẫn chạy trên MacBook; các cron job bạn chọn gọi `os-widget publish` (source "hermes"), token publish đặt trong ~/.hermes/.env; phase 9 đọc mã Hermes để tìm điểm nối trước, rồi trình bạn duyệt danh sách job và nội dung gửi trước khi sửa
- B: cách khác (ghi rõ job nào, gửi gì)
- C: chưa tích hợp Hermes trong M5
Chặn: phase 9 của M5
Seen: [x]
Answer: 2026-11-27 22:24 (file) A

## D40 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:19
Câu hỏi: Roadmap Giai đoạn 5 ghi "tích hợp ba bên gửi thật: nhóm agent blog, Hermes, bộ sinh từ vựng". "Bộ sinh từ vựng" có phải là cron vocab_tick đã chạy thật từ M4 (mỗi giờ gửi một từ trong 62 từ) không?
- A (đề xuất): đúng, là vocab_tick của M4; không viết bộ sinh mới, phase 9 chỉ xác nhận nó đang gửi
- B: không, là một bộ sinh khác (ghi rõ)
Chặn: phase 9 của M5
Seen: [x]
Answer: 2026-11-27 22:24 (file) A

## D41 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:19
Câu hỏi: Link âm thanh của dictionaryapi.dev hiện trả lỗi 403, nên thẻ từ vựng thật luôn đọc bằng giọng hệ thống (app vẫn chạy đúng, chỉ chậm hơn một chút vì thử tải trước). Xử lý thế nào?
- A (đề xuất): lệnh ingest chỉ giữ audio_url tải được; dọn một lần trên server thật các audio_url của dictionaryapi.dev trong 62 từ hiện có (sao lưu bảng trước), để app đọc thẳng bằng giọng hệ thống
- B: giữ nguyên (app tự chuyển sang giọng hệ thống khi tải lỗi)
- C: khác (ghi rõ)
Chặn: phase 3 của M5
Seen:[x]
Answer: 2026-11-27 22:24 (file) A

## D42 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:19
Câu hỏi: Theo dõi mức dùng Cloudflare và Supabase (tiêu chí 7 của PRD) thế nào? Cần một token Cloudflare chỉ đọc (Analytics) lưu trong Keychain; bạn tạo token đó.
- A (đề xuất): đọc nền mỗi ngày từ 2026-11-28 bằng scripts/usage-report.sh (Cloudflare GraphQL với token chỉ đọc trong Keychain, Supabase qua psql), Realtime và egress đọc trên dashboard; tuần chính thức 7 ngày tính từ ngày Mac mini cài xong và đã nối 3 bên gửi; đạt khi mọi số dưới hạn mức miễn phí và không có exceededCpu; nếu số nào vượt 50% hạn mức thì hỏi lại bạn
- B: khác (ghi rõ ngày bắt đầu, nguồn số hoặc ngưỡng)
Chặn: phase 4 và 13 của M5
Seen: [x]
Answer: 2026-11-27 22:24 (file) A, không có mac mini trong plan nữa nên có thể điều chỉnh tuần chính thức

## D43 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:19
Câu hỏi: App báo "server không phản hồi" và "token sai" theo ngưỡng nào?
- A (đề xuất): máy có mạng mà gọi server lỗi liên tục từ 2 phút trở lên thì icon thanh menu đổi sang dấu cảnh báo và menu ghi giờ đồng bộ thành công gần nhất; lỗi 401/403 báo ngay "Token sai" kèm nút mở Cài đặt; máy không có mạng thì ghi "Ngoại tuyến"; không mở popup cho các lỗi này
- B: ngưỡng khác (ghi số phút, hoặc muốn popup)
Chặn: phase 1 của M5
Seen: [x]
Answer: 2026-11-27 22:24 (file) A. Chúng ta chúng ta cũng phải support circuit breaker vaf rate limit khi server looix

## D44 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:31
Câu hỏi: Bạn tạo giúp API token Cloudflare chỉ đọc để script theo dõi mức dùng đọc số liệu Worker?
- A (đề xuất): vào Cloudflare → My Profile → API Tokens → Create Token → Custom, quyền Account / Account Analytics / Read, chỉ cho account của os-widget; rồi cất vào Keychain MacBook bằng lệnh `security add-generic-password -s os-widget-usage -a cloudflare-api-token -w` (lệnh sẽ hỏi giá trị, không hiện ra màn hình). Ghi "A đã cất" khi xong. Không dán token vào chat hay file.
- B: chưa tạo; phần Cloudflare của báo cáo mức dùng bỏ trống, chỉ đo Supabase
Chặn: phase 4 của M5 (phần Cloudflare); phần Supabase chạy ngay
Seen: [x]
Answer: 2026-11-28 12:43 (file) A

## D45 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:31
Câu hỏi: Các ngưỡng circuit breaker và rate limit của app (theo D43) dùng số nào?
- A (đề xuất, số của plan): máy có mạng mà 5 vòng sync hỏng liên tiếp thì ngừng gọi server; nghỉ 30 giây, mỗi lần hỏng tiếp gấp đôi, tối đa 15 phút, lệch ngẫu nhiên ±20%; 429/503 có Retry-After thì nghỉ ít nhất bằng đó (tối đa 15 phút); 401/403 dừng tới khi đổi cấu hình, tự thử lại mỗi 30 phút, có nút "Thử lại ngay"; tối đa 20 request liền, sau đó 1 request mỗi 6 giây (10/phút); Realtime nối lại tối đa 20 lần mỗi giờ
- B: số khác (ghi số muốn đổi)
Chặn: phase 7 của M5 (chạy sau phase 1)
Seen: [x]
Answer: 2026-11-28 12:43 (file) A

## D46 · M5 Hoàn thiện · ANSWERED · 2026-11-27 22:33
Câu hỏi: Phiên m5-p04-cook đã lỡ in mật khẩu DB Supabase một lần ra terminal của chính nó (không ghi vào file hay commit). Có đổi mật khẩu không?
- A (đề xuất): đổi. Supabase → Project Settings → Database → Reset database password, rồi cất mật khẩu mới vào Keychain bằng `security add-generic-password -U -s os-widget-supabase-db -a postgres -w` (lệnh hỏi giá trị, không hiện ra). Worker và app không dùng mật khẩu này nên không bị ảnh hưởng; chỉ các script đo (acceptance, usage) đọc nó. Ghi "A đã đổi" khi xong.
- B: không đổi, vì transcript phiên chỉ nằm trên máy này
Chặn: không chặn việc nào; chỉ là an toàn
Seen: [x]
Answer: 2026-11-28 12:43 (file) A, thêm note lại để supervisor cải thiện việc quản lý credential không bị in ra nữa

## D47 · M5 Hoàn thiện · ANSWERED · 2026-11-27 23:22
Câu hỏi: Bạn duyệt và tự áp workflow báo bài mới của repo blog (cris_blog) chứ? Nội dung file và các bước ở plans/261127-2230-m5-hoan-thien/reports/producer-blog.md (commit 84cac79). Workflow gửi một thông báo khi GitHub App mở PR agent/post/<slug>, và có nút chạy tay (workflow_dispatch). Bước gửi là job riêng, lỗi không làm hỏng CI. Token đi qua secret, không bị in ra. PR từ fork không chạy bước gửi.
- A (đề xuất): duyệt. Trong repo cris_blog: (1) Settings → Secrets → thêm OS_WIDGET_PUBLISH_TOKEN (token publish của os-widget), Variables → thêm OS_WIDGET_SERVER (URL Worker); (2) tạo nhánh chore/notify-os-widget từ main; (3) thêm file .github/workflows/notify-os-widget.yml với nội dung trong báo cáo; (4) mở PR vào main, chờ CI xanh, merge (merge sẽ chạy deploy.yml của blog như mọi lần push lên main). Ghi "A đã merge" khi xong để phiên kiểm chạy thử một lần bằng workflow_dispatch rồi dọn mục thử.
- B: sửa nội dung trước (ghi điều muốn đổi)
- C: chưa tích hợp blog lúc này
Chặn: phase 8 của M5 (bước kiểm và nghiệm thu)
Seen: [x]
Answer: 2026-11-28 12:43 (file) A

## D48 · M5 Hoàn thiện · ANSWERED · 2026-11-27 23:26
Câu hỏi: Bạn duyệt và tự áp cách nối Hermes với widget chứ? Chi tiết, script, lệnh và cách rollback ở plans/261127-2230-m5-hoan-thien/reports/producer-hermes-vocab.md (commit db1ab1a). Hermes không có hook sau cron job, nên đề xuất thêm một cron job "os-widget-publish" (10 phút một lần, không gọi agent) chạy script đọc kết quả mới của job và gửi mỗi lần chạy đúng một mục. Không sửa job gốc, không sửa mã Hermes. Chỉ nối content-studio-source-digest (9:00 thứ Hai); dk-discover đang tạm dừng nên chỉ để sẵn dòng comment. Mục không có link. vocab_tick đã xác nhận đang gửi mỗi giờ (mục gần nhất 22:40).
- A (đề xuất, đúng D39): (1) sao lưu config.yaml, cron/jobs.json và file env của Hermes vào ~/.hermes/backups; (2) `cargo install --path crates/cli` trong repo os-widget; (3) thêm OS_WIDGET_SERVER và OS_WIDGET_PUBLISH_TOKEN (token publish hiện có) vào file env của Hermes, và terminal.env_passthrough cho hai biến đó trong config.yaml; (4) tạo script và job theo báo cáo; (5) `hermes gateway restart` (tránh lúc 9:00 thứ Hai). Đánh đổi: agent trong terminal của Hermes cũng thấy token publish (token này chỉ gửi được mục, không đọc hay xoá). Ghi "A đã áp" khi xong để phiên kiểm chạy thử một lần với kết quả ngày 23/11 rồi dọn mục thử.
- B: như A nhưng script đọc token từ Keychain thay vì file env của Hermes: không cần env_passthrough, không cần restart gateway, agent không thấy token (khác D39 ở chỗ cất token)
- C: sửa đề xuất trước (ghi điều muốn đổi), hoặc chưa nối Hermes lúc này
Chặn: phase 9 của M5 (bước kiểm và nghiệm thu)
Seen: [x]
Answer: 2026-11-28 12:43 (file) A

## D49 · M5 Hoàn thiện · ANSWERED · 2026-11-28 12:45
Câu hỏi: Token Cloudflare (D44) chạy được nhưng chỉ được quyền trên một account nên không tự tra ra mã account; bản đăng nhập wrangler trên máy cũng đã hết hạn. Bạn cung cấp mã account Cloudflare giúp nhé?
- A (đề xuất): lấy mã account 32 ký tự hex trong URL dashboard (dash.cloudflare.com/<mã>/...) rồi cất vào Keychain: `security add-generic-password -U -s os-widget-usage -a cloudflare-account-id -w` (lệnh hỏi giá trị). Khi tạo token, chắc rằng phần Account Resources là đúng account đó. Ghi "A đã cất" khi xong.
- B: chạy `npx -y wrangler@4.169.0 login` một lần trong terminal (mở trình duyệt để đăng nhập); phiên p04 sẽ tự lấy mã account bằng `wrangler whoami`
- C: bỏ phần Cloudflare, chỉ đo Supabase
Chặn: phase 4 của M5 (phần Cloudflare)
Seen: [x]
Answer: 2026-11-28 12:49 (file) A đã cất

## D50 · M5 Hoàn thiện · ANSWERED · 2026-11-28 12:49
Câu hỏi: D49 ghi "A đã cất", nhưng Keychain login của MacBook chưa có mục service "os-widget-usage", account "cloudflare-account-id" (lúc 12:50 chỉ thấy mục cloudflare-api-token). Có thể lệnh lỗi hoặc gõ khác tên. Bạn chạy lại giúp?
- A (đề xuất): chạy đúng lệnh `security add-generic-password -U -s os-widget-usage -a cloudflare-account-id -w`, dán mã account 32 ký tự khi được hỏi (hai lần), rồi kiểm bằng `security find-generic-password -s os-widget-usage -a cloudflare-account-id >/dev/null && echo ok`. Ghi "A đã cất lại" khi thấy ok.
- B: chạy `npx -y wrangler@4.169.0 login` một lần; phiên p04 tự lấy mã account
Chặn: phase 4 của M5 (phần Cloudflare)
Seen: [x]
Answer: 2026-11-28 12:51 (file) A đã cất lại

## D51 · M5 phase 11 (nghiệm thu trên bản app cuối): sửa cửa sổ Cài đặt trước hay sau? · ANSWERED · 2026-11-30 13:23
Câu hỏi: Ở phase 6 bạn thấy cửa sổ Cài đặt không nổi lên trên cùng khi mở. Mã có ý cho nó nổi lên (SettingsWindow.swift gọi NSApp.activate rồi makeKeyAndOrderFront) nhưng không có tác dụng; không yêu cầu PRD nào nói tới. Phase 11 nghiệm thu trên "bản cuối", nên nếu sửa thì nên sửa trước phase 11. Làm thế nào?
Lựa chọn:
A. (Khuyến nghị) Sửa ngay trước phase 11: một session cook (debug nguyên nhân, sửa, test) rồi một session review, cài lại bản mới vào /Applications. Tốn khoảng 1–1,5 giờ máy chạy, bạn chỉ cần nhìn một lần cửa sổ có nổi lên không. Phase 11 chạy sau trên bản đã sửa.
B. Để sau Giai đoạn 5: ghi vào follow-ups, phase 11 chạy ngay trên bản hiện tại (0d89e92 docs, app f443b5e).
C. Sửa sau phase 11 nhưng trong Giai đoạn 5: phase 11 chạy ngay; sau khi sửa phải chạy lại yêu cầu 6 của phase 11 (acceptance-menu-bar.sh 6) trên bản mới.
Chặn: phase 11 (thời điểm chạy và bản app được nghiệm thu)
Seen: [x]
Answer: 2026-11-30 13:24 (file) A
