# Answered decisions

## D1 · Start · ANSWERED · 2026-12-02 09:27
Câu hỏi: Dùng model nào cho các session làm việc (mạnh nhất / mặc định / rẻ hơn)?
- A (đề xuất): opus / sonnet / haiku — giống lần giám sát trước; review và phase 1 (hợp đồng dùng chung) chạy opus, cook thường chạy sonnet, docs chạy haiku
- B: fable / opus / sonnet — chất lượng cao hơn, tốn hạn mức hơn nhiều (lần trước đã chạm 98% hạn mức 5 giờ với phương án A)
- C: sonnet cho mọi vai trò — rẻ nhất, review yếu hơn
Chặn: mọi session (p01, p02, p03, p04)
Seen: [ ]
Answer: 2026-12-02 09:30 (dialog) opus/sonnet/haiku (Đề xuất)

## D2 · Start · ANSWERED · 2026-12-02 09:27
Câu hỏi: Tối đa bao nhiêu session làm việc chạy song song?
- A (đề xuất): 3 — đủ cho p01 và p02 chạy cùng lúc (cook + review gối nhau); plan này chỉ có 2 phase song song được
- B: 2 — nhẹ máy hơn khi build Swift, p01 và p02 vẫn song song nhưng review phải chờ cook kia xong
- C: 1 — tuần tự, chậm hơn khoảng 1 phase
Chặn: mọi session (p01, p02, p03, p04)
Seen: [ ]
Answer: 2026-12-02 09:30 (dialog) 3 (Đề xuất)

## D3 · Start · ANSWERED · 2026-12-02 09:27
Câu hỏi: Sau khi merge xong thì có push main lên origin (git@cris:duylongpro99/os-widget.git) không?
- A (đề xuất): Push một lần khi cả 4 phase xong và phase 4 được chấp nhận — giống lần trước
- B: Push sau mỗi phase merge — 4 lần push
- C: Không push — bạn tự push
Chặn: bước kết thúc (không chặn phase nào)
Seen: [ ]
Answer: 2026-12-02 09:30 (dialog) Push khi xong plan (Đề xuất)

## D4 · p01 · ANSWERED · 2026-12-02 09:27
Câu hỏi: Khi validate plan bạn trả lời "có thể chọn ngày nhắc" cho nhắc nhở theo giờ cố định. Plan đang hiểu là chọn thứ trong tuần (T2–CN). Hiểu vậy đúng không?
- A (đề xuất): Đúng, chọn thứ trong tuần — một giờ + các thứ được chọn, lặp hàng tuần; plan giữ nguyên, không thêm việc
- B: Cả thứ trong tuần lẫn ngày cụ thể trên lịch (ví dụ 15/12) — thêm một kiểu lịch nhắc một lần, cần sửa plan phase 1 và 3 trước khi làm (thêm một session replan, ước khoảng +3 giờ công)
- C: Chỉ ngày cụ thể trên lịch, không lặp theo thứ — cần sửa plan phase 1 và 3
Chặn: p01 (kiểu Schedule), kéo theo p03
Seen: [ ]
Answer: 2026-12-02 09:30 (dialog) Thứ trong tuần (Đề xuất)

## D5 · Scope · ANSWERED · 2026-12-02 09:37
Câu hỏi: Làm sao để hộp thoại hỏi mật khẩu khi build/ký app (codesign) chỉ phải nhập một lần? Session signing-password-prompts-advise (pane cùng tên) sẽ xác định đúng hộp thoại nào đang hiện rồi tư vấn; báo cáo ở plans/261202-0926-local-reminders-supervisor/reports/signing-password-prompts-advise.txt
- A (đề xuất): Áp dụng điều báo cáo tư vấn đề xuất
- B: Bỏ ý tưởng, giữ như hiện nay (nhập mỗi lần)
- C: Hoãn, ghi vào follow-ups.md
Chặn: p04 (build Release, cài và nghiệm thu trên máy); p01, p02, p03 vẫn chạy
Seen: [x]
Answer: 2026-12-02 09:38 (file) A

## D6 · Scope · ANSWERED · 2026-12-02 09:59
Câu hỏi: Session tư vấn báo rằng trong pane của nó bạn đã nói "vậy thôi dừng tại đây, giữ nguyên hành vi", trong khi D5 bạn trả lời "A" (áp dụng đề xuất). Xác nhận giúp: giữ nguyên hộp thoại codesign như hiện nay chứ?
- A (đề xuất): Giữ nguyên, không đổi gì — hôm qua có 23 hộp thoại, hôm nay 2; mỗi lần build/ký vẫn hỏi mật khẩu keychain login, build lúc khoá màn hình hoặc vắng mặt sẽ đứng chờ (phase 4 có build Release)
- B: Tôi ghi lệnh `security set-key-partition-list` thành một việc cho bạn tự chạy một lần (gõ mật khẩu login một lần ở dấu nhắc ẩn) — sau đó 0 hộp thoại mỗi build, có lệnh kiểm tra và hoàn tác
Chặn: p04 (build Release, cài và nghiệm thu trên máy); p03 vẫn chạy
Seen: [ ]
Answer: 2026-12-02 10:19 (dialog) Giữ nguyên (Đề xuất)

## D7 · p04 · ANSWERED · 2026-12-02 13:53
Câu hỏi: Bạn muốn làm bài kiểm tra khoá/ngủ máy (A1, A2) lúc 14:00, nhưng app đang dính lỗi "nhắc theo thời gian dùng máy dừng hẳn sau khi khoá + ngủ" và bản sửa chưa có trước 14:00. Làm thế nào?
- A (đề xuất): Hoãn, chỉ làm một lần sau khi bản sửa được cài (ước chừng 15:00–15:30); tôi bỏ A1 và A2, tạo một việc mới với giờ cụ thể và báo bạn trước 10 phút. Bạn chỉ phải làm 17 phút một lần.
- B: Vẫn làm lúc 14:00 trên bản đang lỗi, rồi làm lại lần nữa sau khi sửa. Lần 14:00 chỉ kiểm được phần nhắc theo giờ, ngủ máy và widget; phần nhắc theo thời gian dùng máy chắc chắn trượt, và trạng thái lỗi đang giữ làm bằng chứng cho session debug có thể bị xáo trộn. Tổng cộng bạn làm hai lần 17 phút.
Chặn: p04 (phần khoá, để máy yên, ngủ máy)
Seen: [x]
Answer: 2026-12-02 13:54 (file) A

## D8 · p04 · ANSWERED · 2026-12-02 21:20
Câu hỏi: Lượt 21:00 đạt mọi thứ trừ một điểm của AC4: máy thức lúc 21:10:48 thay vì 21:08, nên cả hai nhắc theo giờ đều đã quá cửa sổ nhắc bù 2 phút và (đúng thiết kế) không bắn. Trường hợp "thức trong cửa sổ thì bắn bù đúng một lần" vì vậy chưa thấy trên máy thật, mới chỉ có unit test. Xử lý thế nào?
- A (đề xuất): Làm thêm một lượt 3 phút, không cần canh giây: tôi báo giờ T; đúng T bạn chọn menu Apple → Ngủ, khoảng 2 phút sau đánh thức và mở khoá (trễ tới 50 phút vẫn được vì nhắc bù để mặc định 60 phút). Session tự đặt một nhắc theo giờ rơi vào lúc máy ngủ và tự gỡ sau đó.
- B: Chấp nhận unit test cho điểm này, đánh dấu phase 4 và plan xong ngay; báo cáo nghiệm thu ghi AC4 "đạt một phần trên máy, phần bắn bù chỉ có unit test".
Chặn: p04 (dấu xong của phase 4 và của plan, push main)
Seen: [ ]
Answer: 2026-12-02 21:44 (chat) B
