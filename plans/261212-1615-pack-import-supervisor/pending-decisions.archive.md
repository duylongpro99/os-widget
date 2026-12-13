# Answered decisions

## D1 · Start: model · ANSWERED · 2026-12-12 16:17
Câu hỏi: Dùng model nào cho từng bậc worker (mạnh nhất / mặc định / rẻ hơn)?
- A (Đề xuất): opus / sonnet / haiku, giống các lần giám sát trước. p01, p02, p03 (đổi envelope, migration, quyền route) và mọi review chạy opus; p04, p05, p06 chạy sonnet.
- B: opus / opus / sonnet: chắc hơn, tốn quota hơn khoảng gấp đôi cho p04–p06.
- C: opus / codex:<model> / haiku: bậc mặc định chạy envoy (codex, agy, omp, grok có sẵn); envoy chạy không sandbox và không hỏi quyền. Không khuyến nghị.
Chặn: mọi session (p01 trước tiên)
Seen: [ ]
Answer: 2026-12-12 16:18 (dialog) opus/sonnet/haiku (Đề xuất)

## D2 · Start: cap · ANSWERED · 2026-12-12 16:17
Câu hỏi: Tối đa bao nhiêu worker session chạy song song?
- A (Đề xuất): 2. Máy này 10 nhân, 16 GB; preflight tính ra 2. Plan chỉ có một chỗ song song (p02 SQL và p05 app sau khi p01 xong), nên 2 là đủ; test nặng vẫn xếp hàng qua heavy-run.sh.
- B: 3, như lần giám sát nhắc giờ; không nhanh hơn với plan này mà tốn RAM hơn khi Docker (supabase) và xcodebuild chạy cùng lúc.
Chặn: mọi session
Seen: [ ]
Answer: 2026-12-12 16:18 (dialog) 2 (Đề xuất)

## D3 · Start: post-merge · ANSWERED · 2026-12-12 16:17
Câu hỏi: Sau khi merge thì làm gì với origin?
- A (Đề xuất): git push origin main một lần khi xong plan (sau p06, hoặc p07 nếu chạy), như các lần trước.
- B: push sau mỗi phase được chấp nhận.
- C: không push; anh tự push.
Chặn: không chặn phase nào; chỉ bước cuối
Seen: [ ]
Answer: 2026-12-12 16:18 (dialog) Push khi xong plan (Đề xuất)

## D4 · Start: plan files · ANSWERED · 2026-12-12 16:17
Câu hỏi: Bản sửa plan 261202-1505 (plan.md sửa, 8 phase cũ xoá, 7 phase mới chưa track) chưa được commit, và thư mục repo chính đang ở nhánh feat/language-pack-schema (cùng commit 38806c5 với main). Xử lý thế nào?
- A (Đề xuất): Supervisor commit riêng thư mục plans/261202-1505-enrichment-pipeline/ lên main ngay (một commit docs, không đụng file khác của anh), rồi git switch main trong thư mục repo chính (cùng commit nên không đổi file nào; các file chưa commit khác của anh giữ nguyên). Worktree của cook có plan mới, review đánh dấu Done trên file đã track.
- B: Không commit bây giờ; cook đọc plan bằng đường dẫn tuyệt đối trong thư mục chính, review p01 commit plan cùng dấu Done (cách đã làm ở plan nhắc giờ). Vẫn cần switch sang main để review merge.
- C: Anh tự commit và switch, báo lại khi xong.
Chặn: p01-cook
Seen: [ ]
Answer: 2026-12-12 16:18 (dialog) Supervisor commit + switch (Đề xuất)

## D5 · p07: scope · ANSWERED · 2026-12-12 16:17
Câu hỏi: p07 (trang import trên web) chỉ bắt đầu khi plan web-app 261202-1503 xong, mà plan đó vẫn "pending". Lần giám sát này làm gì với p07?
- A (Đề xuất): Kết thúc giám sát sau p06; p07 ghi vào follow-ups và chạy trong lần giám sát của plan web-app hoặc sau nó.
- B: Giám sát luôn plan web-app trước rồi quay lại p07 (thêm cả một plan nữa vào phạm vi, nhiều ngày).
- C: Tạm dừng (pause) sau p06 và chờ anh báo plan web-app xong.
Chặn: chỉ p07
Seen: [x]
Answer: 2026-12-12 16:20 (file) update followup vào web app plan

## D6 · plan: Q1 · ANSWERED · 2026-12-12 16:17
Câu hỏi: (Câu mở 1 của plan) `os-widget ingest words|book` và `POST /vocab/words` vẫn ghi vào pack english qua Free Dictionary. Ingest lại một từ đã import sẽ ghi đè entry và đưa bản dịch của nó về pending. Giữ hay bỏ?
- A (Đề xuất): Giữ nguyên trong plan này (đúng non-goal "không đổi ingest"); p06 ghi rõ rủi ro ghi đè trong docs/setup-guide.md; bỏ ingest là một follow-up riêng.
- B: Bỏ (retire) ingest và POST /vocab/words trong plan này để import là đường ghi duy nhất: thêm việc vào p03/p04 (gỡ route, lệnh, test, docs), khoảng 3–4 giờ.
- C: Giữ, nhưng ingest bỏ qua từ đã có trong pack (không ghi đè): sửa SQL vocab ingest, khoảng 2 giờ, thêm vào p02.
Chặn: p02/p04 nếu chọn B hoặc C; nếu A thì chỉ p06 docs
Seen: [x]
Answer: 2026-12-12 16:20 (file) B

## D7 · plan: Q2 · ANSWERED · 2026-12-12 16:17
Câu hỏi: (Câu mở 2 của plan) Có cần lệnh export (pack → .xlsx/.json cùng định dạng) để sửa mục cũ rồi import lại không?
- A (Đề xuất): Không trong plan này; ghi vào follow-ups. Import đã idempotent, nên khi cần chỉ thêm một lệnh đọc pack_words.
- B: Có, thêm vào p04 (CLI) và một hàm SQL pack_export ở p02, khoảng 4–5 giờ.
Chặn: p02/p04 nếu chọn B; không chặn gì nếu A
Seen: [x]
Answer: 2026-12-12 16:20 (file) A

## D8 · p06: live · ANSWERED · 2026-12-12 16:17
Câu hỏi: p06 thay đổi hệ thống thật: cài bản app mới đè /Applications, backup DB, supabase db push migration 20261213000000_pack_import.sql, wrangler deploy Worker, tạo pack thử `import-test` trên DB thật (có một file ja). Ai làm và dùng thông tin đăng nhập nào?
- A (Đề xuất): Session p06 làm hết bằng đăng nhập supabase/wrangler sẵn có trên máy và publish token như ingest đang đọc (không in giá trị), theo đúng thứ tự: cài app → backup → migration list --linked sạch → push → deploy; cuối cùng unpublish và xoá pack import-test. Supervisor hỏi lại anh một lần ngay trước khi push nếu backup hoặc migration list có gì lạ.
- B: Như A nhưng giữ lại pack import-test (unpublished) để xem sau.
- C: Anh tự chạy backup/push/deploy; session p06 chỉ chuẩn bị lệnh và kiểm tra sau.
Chặn: p06 (hỏi sớm để không chờ lúc đó)
Seen: [x]
Answer: 2026-12-12 16:20 (file) A
