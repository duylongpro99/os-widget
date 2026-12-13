# Answered decisions

## D1 · Config · ANSWERED · 2026-11-30 19:00
Câu hỏi: Model cho từng bậc worker (mạnh nhất cho plan/review/debug, mặc định cho cook, rẻ cho docs)?
- A (đề xuất): opus / sonnet / haiku — như lần giám sát M3–M5 trước
- B: fable / opus / sonnet — mạnh hơn, tốn hơn
- C: opus / opus / sonnet — cook UI SwiftUI dùng opus
Chặn: mọi session (chưa mở session nào)
Seen: [ ]
Answer: 2026-11-30 19:01 (dialog) opus/sonnet/haiku (Đề xuất)

## D2 · Config · ANSWERED · 2026-11-30 19:00
Câu hỏi: Tối đa bao nhiêu worker session chạy song song?
- A (đề xuất): 3 — đủ cho đợt 2 (p03, p04, p07 file tách biệt)
- B: 2 — p01 + p02 song song, đợt 2 chạy 2 rồi 1
- C: 1 — tuần tự, chậm nhất
Chặn: mọi session
Seen: [ ]
Answer: 2026-11-30 19:01 (dialog) 3 (Đề xuất)

## D3 · Config · ANSWERED · 2026-11-30 19:00
Câu hỏi: Sau khi merge, có push main lên origin không?
- A (đề xuất): push một lần khi cả plan xong và p09 đạt
- B: push sau mỗi phase được chấp nhận
- C: không push, bạn tự push
Chặn: bước post-merge (không chặn session nào)
Seen: [ ]
Answer: 2026-11-30 19:01 (dialog) Push khi xong plan (Đề xuất)

## D4 · p09 Verification · ANSWERED · 2026-11-30 19:56
Câu hỏi: Lượt kiểm tra cuối (phase 9) cần cài bản mới đè lên /Applications/OSWidget.app đang chạy (giữ token, dữ liệu widget) rồi bạn tự xem trên máy: 6 trạng thái icon, Reduce Motion, sáng/tối, danh sách và giới hạn 320 pt, cửa sổ chi tiết, widget mọi cỡ và chế độ mờ, bấm widget mở đúng mục, Login Items. Làm thế nào?
- A (đề xuất): Một session cài đè bản Release mới, chạy scripts acceptance, rồi hướng dẫn bạn từng mục checklist và ghi kết quả (cần bạn ngồi máy khoảng 20–30 phút).
- B: Session chỉ cài đè và chạy scripts acceptance; bạn tự làm checklist thủ công sau và báo kết quả.
- C: Không cài đè; chỉ cập nhật tài liệu, để bạn tự cài và kiểm tra sau (phase 9 ở trạng thái chưa xong).
Chặn: p09 (bắt đầu sau khi p06 và p08 được merge)
Seen: [x]
Answer: 2026-11-30 19:57 (file) A

## D5 · Follow-ups · ANSWERED · 2026-12-01 10:54
Câu hỏi: Đổi tên file app thành "What's up.app" để Login Items hiện "What's up" (đổi đường dẫn cài, script, docs; bundle id giữ nguyên)?
- A (đề xuất): Có, đổi tên file app (bundle id, Keychain và App Group giữ nguyên; bản cũ OSWidget.app được gỡ khi cài)
- B: Không, giữ OSWidget.app, chấp nhận Login Items hiện "OSWidget"
Chặn: follow-ups plan
Seen: [ ]
Answer: 2026-12-01 10:55 (dialog) Đổi tên (Đề xuất)

## D6 · Follow-ups · ANSWERED · 2026-12-01 10:54
Câu hỏi: Thời gian tương đối ("43 phút", "3 giờ") luôn hiện tiếng Việt như phần còn lại của app, thay vì theo ngôn ngữ hệ thống (máy này đang ra "3 hours")?
- A (đề xuất): Có, luôn tiếng Việt (vi_VN) ở danh sách, cửa sổ lớn và widget
- B: Không, giữ theo ngôn ngữ hệ thống
Chặn: follow-ups plan
Seen: [ ]
Answer: 2026-12-01 10:55 (dialog) Theo hệ thống

## D7 · Follow-ups · ANSWERED · 2026-12-01 11:23
Câu hỏi: Tài khoản đã dùng 98% giới hạn 5 giờ (reset 14:10) và 95% giới hạn tuần (còn 2 ngày 10 giờ). Còn phase 1, 4, 5, 7 (khoảng 6–7 session nữa). Tiếp tục hay tạm dừng follow-ups?
- A (đề xuất): Cho 2 session đang chạy (phase 4, 5) làm xong rồi tạm dừng; mở tiếp phase 1 và 7 sau khi giới hạn tuần reset
- B: Tiếp tục ngay sau 14:10, chấp nhận có thể hết giới hạn tuần cho các việc khác
- C: Dừng hẳn ngay bây giờ, giữ nhánh phase 4, 5 để làm sau
Chặn: mở session mới (fu-p01, fu-p07, các review)
Seen: [x]
Answer: 2026-12-01 11:33 (file) đã reset, tiếp tục
