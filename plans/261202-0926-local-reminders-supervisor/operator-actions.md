# Operator actions
Steps only the operator can run. Reply in chat with the Reply: line of each one.

## A1 · DONE · 2026-12-02 10:57 · Kiểm tra khoá màn hình, để máy yên và ngủ máy cho nhắc nhở (11:23–11:40 hôm nay, khoảng 17 phút)
Vì sao: chỉ bạn mới khoá, mở khoá và cho máy ngủ được; đây là phần còn lại của AC2, AC4 và AC6 (widget). Session local-reminders-p04-verify đã cài sẵn mọi thứ (ngưỡng nghỉ 2 phút, nhắc 2 phút tự bật lúc 11:20, nhắc theo giờ 11:36 và 11:39) và sẽ tự đọc log sau đó; bạn không cần đọc hay đánh giá gì.
Lưu ý: bước 7 và 8 cho máy ngủ khoảng 4 phút tổng cộng; các session Claude khác trên máy sẽ tạm dừng trong lúc đó. Nếu không bắt đầu được lúc 11:23, nhắn giờ bạn muốn bắt đầu, session sẽ dời các mốc.

1. 11:23 — hiện desktop; ở widget What's up cỡ lớn, dòng đầu "Thử nhắc 2 phút (đã sửa)": bấm nút đã đọc, rồi bấm nút xoá.
2. 11:25:00 — khoá màn hình (Ctrl+Cmd+Q).
3. 11:26:00 — chạm chuột cho màn hình khoá sáng lên, KHÔNG mở khoá.
4. 11:27:15 — mở khoá, rồi dùng máy bình thường tới 11:29:30.
5. 11:29:30 đến 11:32:00 — không chạm vào máy (không khoá).
6. 11:32:00 đến 11:35:00 — dùng máy bình thường.
7. 11:35:00 — menu Apple → Sleep. 11:37:30 — đánh thức máy (mở khoá nếu được hỏi).
8. 11:38:30 — menu Apple → Sleep. 11:40:00 — đánh thức máy, mở khoá. Xong.

Check: session local-reminders-p04-verify đọc log reminder/widget/sync của app: không bắn trong lúc khoá; bắn khoảng 11:29:15 và 11:34; đúng một lần nhắc theo giờ khi thức lúc 11:37:30; không bắn khi thức lúc 11:40; không có yêu cầu nào gửi lên server cho dòng nhắc nhở cục bộ.
Rollback: none needed — không có gì bị đổi ngoài app; sau khi kiểm xong session trả ngưỡng về 5 và 60 phút và xoá các nhắc nhở thử.
Reply: A1 done (or say what failed)
Done: 2026-12-02 13:54 KHÔNG thực hiện — bỏ theo trả lời D7 của operator lúc 13:54: "A" (hoãn, bỏ A1 và A2, tạo việc mới sau khi cài bản sửa)

## A2 · DONE · 2026-12-02 11:37 · Kiểm tra khoá màn hình, để máy yên và ngủ máy cho nhắc nhở — thay cho A1, bắt đầu lúc nào bạn rảnh (khoảng 17 phút)
Vì sao: mốc 11:23–11:40 của A1 đã qua mà chưa làm. Lần này không có giờ cố định: bạn bắt đầu khi rảnh, và session local-reminders-p04-verify tự nhận ra lúc bạn khoá màn hình rồi tính các mốc theo đó. Chỉ bạn mới khoá, mở khoá và cho máy ngủ được; đây là phần còn lại của AC2, AC4 và AC6 (widget). Bạn không cần đọc hay đánh giá gì; chỉ cần một đồng hồ bấm giờ (hoặc nhìn đồng hồ) tính từ lúc khoá.
Lưu ý: hai lần ngủ máy ở bước 7 và 8 dài tổng cộng khoảng 4 phút; các session Claude khác trên máy sẽ tạm dừng trong lúc đó.

1. Khi sẵn sàng: hiện desktop; ở widget What's up cỡ lớn, dòng nhắc nhở thử trên cùng ("Thử nhắc 2 phút…"): bấm nút đã đọc, rồi bấm nút xoá.
2. Khoá màn hình (Ctrl+Cmd+Q) và bắt đầu tính giờ. Gọi thời điểm này là phút 0.
3. Phút 1: chạm chuột cho màn hình khoá sáng lên, KHÔNG mở khoá.
4. Phút 2:15 (hoặc muộn hơn một chút): mở khoá, rồi dùng máy bình thường tới phút 4:30.
5. Phút 4:30 đến phút 7: không chạm vào máy (không khoá).
6. Phút 7 đến phút 10: dùng máy bình thường.
7. Phút 10: menu Apple → Sleep. Phút 12:30: đánh thức máy (mở khoá nếu được hỏi).
8. Phút 13:30: menu Apple → Sleep. Phút 15: đánh thức máy, mở khoá. Xong.

Check: session local-reminders-p04-verify đọc log của app: không bắn trong lúc khoá; bắn khoảng 2 phút sau khi mở khoá và khoảng 2 phút sau khi bạn dùng máy lại ở bước 6; đúng một lần nhắc theo giờ khi thức ở phút 12:30; không bắn khi thức ở phút 15; không có yêu cầu nào gửi lên server cho dòng nhắc nhở cục bộ.
Rollback: none needed — không có gì bị đổi ngoài app; sau khi kiểm xong session trả ngưỡng về 5 và 60 phút và xoá các nhắc nhở thử.
Reply: A2 done (or say what failed)
Done: 2026-12-02 13:54 KHÔNG thực hiện — bỏ theo trả lời D7 của operator lúc 13:54: "A" (hoãn, bỏ A1 và A2, tạo việc mới sau khi cài bản sửa)

## A3 · DONE · 2026-12-02 14:13 · Mở cửa sổ Cài đặt ngay bây giờ, rồi kiểm khoá, nghỉ và ngủ máy cho nhắc nhở lúc 14:40–14:57 (một lần, 7 thao tác)
Vì sao: bản mới (có log tạm dừng/chạy lại) đã cài lúc 14:11. Session local-reminders-p04-verify không tự mở được Cài đặt (phải Control-bấm icon), và chỉ bạn mới khoá máy, rời máy và cho máy ngủ được. Đây là phần còn lại của AC2, AC4 và AC6 (widget). Bạn không cần đọc hay đánh giá gì; session tự chuẩn bị nhắc nhở thử và tự đọc log.
Lưu ý: bước 7 cho máy ngủ 6 phút; các session Claude khác trên máy tạm dừng trong lúc đó. Nếu không kịp mốc 14:40, nhắn tôi giờ khác, đừng tự bắt đầu lệch giờ.

1. Ngay bây giờ (trước 14:25): Control-bấm icon What's up trên thanh menu → "Cài đặt…" → chọn tab "Nhắc nhở" → để cửa sổ mở (nằm sau cửa sổ khác cũng được, đừng đóng tới khi xong). Trong lúc chờ sẽ có vài popup nhắc thử, cứ để yên hoặc bấm tắt.
2. 14:40 — bỏ tay khỏi máy: không chạm, không khoá.
3. 14:43 — dùng máy bình thường lại.
4. 14:44 — khoá màn hình (Control-Command-Q).
5. 14:47 — mở khoá, dùng máy bình thường.
6. 14:48 — hiện desktop; ở widget What's up cỡ lớn, dòng nhắc nhở thử trên cùng ("Thử nhắc…"): bấm nút đã đọc, rồi bấm nút xoá.
7. 14:51 — menu Apple → Ngủ (Sleep). 14:57 — đánh thức máy, mở khoá. Xong.

Check: session local-reminders-p04-verify đọc log của app: bộ đếm về 0 sau khi bạn rời máy; tạm dừng lúc khoá và chạy lại lúc mở khoá, nhắc thử bắn khoảng 3 phút sau đó; tạm dừng khi ngủ; khi thức lúc 14:57 có đúng một lần nhắc theo giờ (nhắc lỡ 1 phút), không có lần nào cho nhắc lỡ 4 phút; thao tác trên widget không gửi yêu cầu nào lên server.
Rollback: none needed — không có gì bị đổi ngoài app; sau khi kiểm xong session tắt nhắc thử và trả các ngưỡng về 5 và 60 phút.
Reply: A3 done (or say what failed)
Done: 2026-12-02 14:15 KHÔNG thực hiện — dời giờ theo lời operator lúc 14:14: "đổi sang test lúc 17h nhé, hiện tôi cần sử dụng máy"; thay bằng việc mới

## A4 · DONE · 2026-12-02 14:15 · Mở cửa sổ Cài đặt trước 16:40, rồi kiểm khoá, nghỉ và ngủ máy cho nhắc nhở lúc 17:00–17:17 (một lần, 7 thao tác)
Vì sao: bản mới (có log tạm dừng/chạy lại) đã cài lúc 14:11. Session local-reminders-p04-verify không tự mở được Cài đặt (phải Control-bấm icon), và chỉ bạn mới khoá máy, rời máy và cho máy ngủ được. Đây là phần còn lại của AC2, AC4 và AC6 (widget). Bạn không cần đọc hay đánh giá gì; session tự chuẩn bị nhắc nhở thử và tự đọc log.
Lưu ý: bước 7 cho máy ngủ 6 phút; các session Claude khác trên máy tạm dừng trong lúc đó. Nếu không kịp mốc 17:00, nhắn tôi giờ khác, đừng tự bắt đầu lệch giờ.

1. Lúc nào tiện, trước 16:40 (mất khoảng 5 giây): Control-bấm icon What's up trên thanh menu → "Cài đặt…" → chọn tab "Nhắc nhở" → để cửa sổ mở (nằm sau cửa sổ khác cũng được, đừng đóng tới khi xong). Trong lúc chờ sẽ có vài popup nhắc thử, cứ để yên hoặc bấm tắt.
2. 17:00 — bỏ tay khỏi máy: không chạm, không khoá.
3. 17:03 — dùng máy bình thường lại.
4. 17:04 — khoá màn hình (Control-Command-Q).
5. 17:07 — mở khoá, dùng máy bình thường.
6. 17:08 — hiện desktop; ở widget What's up cỡ lớn, dòng nhắc nhở thử trên cùng ("Thử nhắc…"): bấm nút đã đọc, rồi bấm nút xoá.
7. 17:11 — menu Apple → Ngủ (Sleep). 17:17 — đánh thức máy, mở khoá. Xong.

Check: session local-reminders-p04-verify đọc log của app: bộ đếm về 0 sau khi bạn rời máy; tạm dừng lúc khoá và chạy lại lúc mở khoá, nhắc thử bắn khoảng 3 phút sau đó; tạm dừng khi ngủ; khi thức lúc 17:17 có đúng một lần nhắc theo giờ (nhắc lỡ 1 phút), không có lần nào cho nhắc lỡ 4 phút; thao tác trên widget không gửi yêu cầu nào lên server.
Rollback: none needed — không có gì bị đổi ngoài app; sau khi kiểm xong session tắt nhắc thử và trả các ngưỡng về 5 và 60 phút.
Reply: A4 done (or say what failed)
Done: 2026-12-02 15:41 KHÔNG thực hiện ở mốc 17:00 — dời lên ngay theo lời operator lúc 15:41: "trigger luôn đi tôi sẵn sàng rồi"; thay bằng việc mới

## A5 · DONE · 2026-12-02 15:41 · Kiểm khoá, nghỉ và ngủ máy cho nhắc nhở lúc 15:51–16:10 hôm nay (một lần, 7 thao tác)
Vì sao: bạn báo đã sẵn sàng nên bài kiểm tra dời từ 17:00 lên ngay bây giờ. Chỉ bạn mới khoá máy, rời máy và cho máy ngủ được; đây là phần còn lại của AC2, AC4 và AC6 (widget). Bạn không cần đọc hay đánh giá gì; session local-reminders-p04-verify tự chuẩn bị nhắc nhở thử và tự đọc log. Giữ cửa sổ Cài đặt của What's up mở tới khi xong.
Lưu ý: bước 7 cho máy ngủ 6 phút; các session Claude khác trên máy tạm dừng trong lúc đó. Sẽ có một hai popup nhắc thử trước 15:51, cứ để yên.

1. 15:51 — hiện desktop; ở widget What's up cỡ lớn, dòng nhắc nhở thử trên cùng ("Thử…"): bấm nút đã đọc, rồi bấm nút xoá.
2. 15:53 — bỏ tay khỏi máy: không chạm, không khoá.
3. 15:56 — dùng máy bình thường lại.
4. 15:57 — khoá màn hình (Control-Command-Q).
5. 16:00 — mở khoá, dùng máy bình thường.
6. 16:04 — menu Apple → Ngủ (Sleep).
7. 16:10 — đánh thức máy, mở khoá. Xong.

Check: session local-reminders-p04-verify đọc log của app: thao tác trên widget không gửi yêu cầu nào lên server; bộ đếm về 0 sau khi bạn rời máy; tạm dừng lúc khoá và chạy lại lúc mở khoá, nhắc thử bắn khoảng 3 phút sau đó; tạm dừng khi ngủ; khi thức lúc 16:10 có đúng một lần nhắc theo giờ (nhắc lỡ 1 phút), không có lần nào cho nhắc lỡ 4 phút.
Rollback: none needed — không có gì bị đổi ngoài app; sau khi kiểm xong session tắt nhắc thử và trả các ngưỡng về 5 và 60 phút.
Reply: A5 done (or say what failed)
Done: 2026-12-02 17:19 Làm một phần lúc 15:51–16:10 (theo log: rời máy và khoá đạt, không có lệnh Sleep, bước widget bấm nhầm do hướng dẫn sai); phần còn lại theo lời operator lúc 17:18: "1. bạn làm được mà 2. tôi sẽ làm lúc 21h"

## A6 · DONE · 2026-12-02 17:19 · Lượt bổ sung: khoá ngắn và ngủ máy cho nhắc bù, 21:00–21:08 hôm nay (4 thao tác)
Vì sao: lượt 15:53 đã đạt phần rời máy và phần khoá, nhưng lúc máy ngủ (16:21–17:16) không có nhắc theo giờ nào đến hạn nên chưa kiểm được nhắc bù sau khi ngủ (AC4), và chưa kiểm được "khoá đủ lâu thì bộ đếm đặt lại" (AC2). Chỉ bạn mới khoá và cho máy ngủ được. Session local-reminders-p04-verify tự chuẩn bị nhắc thử từ 20:50 và tự đọc log; bạn không cần đọc hay đánh giá gì. Giữ cửa sổ Cài đặt của What's up mở.
Lưu ý: máy ngủ 4 phút ở bước 3; các session Claude khác trên máy tạm dừng trong lúc đó. Phải là lệnh Ngủ (Sleep) trong menu Apple, không phải chỉ khoá màn hình. Sẽ có một hai popup nhắc thử quanh 21:00, cứ để yên. Nếu không kịp 21:00, nhắn tôi giờ khác, đừng tự bắt đầu lệch giờ.

1. 21:00 — dùng máy bình thường 1 phút, rồi 21:01 khoá màn hình (Control-Command-Q).
2. 21:03 — mở khoá, dùng máy bình thường.
3. 21:04 — menu Apple → Ngủ (Sleep).
4. 21:08 — đánh thức máy, mở khoá. Xong.

Check: session local-reminders-p04-verify đọc log của app: bộ đếm khoảng 60 giây về 0 sau lần khoá 2 phút; tạm dừng khi ngủ; khi thức lúc 21:08 có đúng một lần nhắc theo giờ (nhắc lỡ 1 phút), không có lần nào cho nhắc lỡ 3 phút.
Rollback: none needed — không có gì bị đổi ngoài app; sau khi kiểm xong session tắt và xoá nhắc thử, trả các ngưỡng về 5 và 60 phút.
Reply: A6 done (or say what failed)
Done: 2026-12-02 21:10 A6 done
