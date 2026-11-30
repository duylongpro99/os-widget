# Nghiệm thu PRD §10.1–10.6 trên MacBook

Ngày 2026-11-30 (Asia/Saigon), MacBook, session `m5-p11-acceptance`. App cài là bản merge `b4eee77` (sửa cửa sổ Cài đặt), cài lúc 13:43:33, PID 93681, một widget. Server `https://os-widget.longdaobk17.workers.dev`. Operator nhìn và thao tác tay; câu trả lời được relay qua supervisor `supervisor-project` và trích nguyên văn dưới đây. Câu "y" đưa vào script là câu operator trả lời, không phải session tự đoán. Không có Mac thứ hai (D37); "máy khác" là runner GitHub Actions của blog và nơi chạy Hermes.

## Kết luận

| # | PRD §10 | Kết quả |
|---|---|---|
| 1 | Publish từ máy khác hiện popup trong 5 giây | PASS (blog `latency_ms=1159`; Hermes: bằng chứng 09:25 và Phase 9, operator chấp nhận) |
| 2 | Cùng mục ở đầu widget và đầu danh sách | PASS |
| 3 | Đã đọc đồng bộ (thiết bị kia giả bằng API) | PASS (3a xác nhận sau khi đã xảy ra, xem mục 3) |
| 4 | Tắt mạng, publish ba mục, bật lại | Không kiểm được; operator chấp nhận |
| 5 | Thẻ từ vựng đủ trường FR-15 và phát âm được | PASS trong danh sách và về trường; bấm trên popup: operator chấp nhận bằng thẻ thử `kind` `vocab` |
| 6 | Mục `kind` lạ hiện `title` và `summary` | PASS |

Cách chạy: `acceptance-menu-bar.sh` đọc y/n từ `/dev/tty`, nên session chạy nó qua một wrapper pty ngoài repo. `acceptance-widget.sh` chạy qua cùng wrapper với `OPERATOR_INPUT=/dev/tty`. Wrapper đưa vào pty từng dòng trả lời đã relay. Token đọc từ Keychain vào biến môi trường của đúng lệnh dùng nó, không in ra. Dòng log lấy bằng `/usr/bin/log show --info` ngay sau mỗi bước, hoặc bằng `log stream` chạy trong lúc chờ; dòng `info` của app hết hạn sau vài phút.

## 1. Popup trong 5 giây với bên gửi thật

**Blog (runner GitHub Actions).** Operator cho session tự chạy workflow một lần. Operator (13:52): "1. có / 2. b". Lệnh `gh workflow run notify-os-widget.yml -R duylongpro99/cris_blog -f slug=m5-p11-popup` lúc 13:52:55, run 46369538466. Log runner: "os-widget responded HTTP 201 for blog:m5-p11-popup:pr", "item id: e7e32d22-6973-4083-9bae-30f398ed84d8".

```text
13:53:07.480 sync.applied seq=760..780 new=1
13:53:07.513 popup.shown id=e7e32d22-6973-4083-9bae-30f398ed84d8 others=0 latency_ms=1159
13:53:07.537 widget.timeline family=medium items=3 unread=20 top=e7e32d22-…
13:53:07.646 widget.timeline family=large items=6 unread=20 top=e7e32d22-…
```

Operator (~13:54): "3,y 4,y" (thấy popup "m5-p11-popup"; mục đó ở đầu widget vừa, widget lớn và đầu danh sách).

Bằng chứng phụ: lúc 15:58:59 một thông báo blog thật (PR do nhóm agent mở, `blog:rs-10-y-tuong-giua-chung:pr`, `created_at` 08:58:58.645Z) cũng hiện popup: `popup.shown id=40d66ee0-8c0a-4394-a84c-454c254bb7e3 others=0 latency_ms=494`. Mục thật, không xoá.

**Hermes.** Bộ gửi của Hermes (cron `5a5dd874ca73`) chỉ publish khi job tuần `content-studio-source-digest` có lần chạy mới. Lần chạy hôm nay đã gửi mục `737f7b25-853e-4c8d-975f-82c10a068bf7` (`hermes:content-studio-source-digest:2026-11-30_09-15-28`, `created_at` 09:25:25.365). Dòng `popup.shown` của mục đó đã hết hạn trong log khi phase này bắt đầu. Dòng widget còn lại:

```text
09:25:27.044 widget.timeline family=medium items=3 unread=21 top=737f7b25-…
09:25:27.161 widget.timeline family=large items=6 unread=21 top=737f7b25-…
```

Từ `created_at` tới widget là 1,7 s, cùng vòng sync sinh popup. Phase 9 đã đo popup của mục Hermes đầu tiên: `popup.shown id=69b0564b-… latency_ms=1193` ([producer-hermes-vocab.md](producer-hermes-vocab.md)). Operator chọn chấp nhận bằng chứng này thay vì chạy tay job Hermes thêm một lần (câu 2, "b").

## 2. Đầu widget và đầu danh sách

`scripts/acceptance-widget.sh 2`, run `m3-20261130T135519-7797`, widget vừa và lớn. Từ `sync.applied` tới `widget.timeline`, chậm nhất mỗi vòng là 156, 159, 255, 184 và 176 ms. Script in `PASS 2 top in under 5 s in 5 rounds (worst per round: 156 159 255 184 176 ms); operator saw it on top`. Câu hỏi "top 5" chờ từ 13:58 tới 14:36, vì monitor của session bỏ lỡ dòng hỏi. Thứ tự đầu widget không đổi trong lúc đó, vì không có mục mới nào tới. Operator (~14:36): "y". Mục blog của yêu cầu 1 cũng ở đầu widget và đầu danh sách (mục 1). Năm mục thử đã tự xoá (204).

## 3. Đã đọc đồng bộ qua server

Thiết bị kia vẫn giả bằng API với token client (không có Mac thứ hai, D37).

`scripts/acceptance-menu-bar.sh 3`, run `m2-20261130T143819-32877`:

- **3a** (PATCH đã đọc bằng API rồi app nhận). Lệch thời điểm: operator mở danh sách lúc 14:38:58, bấm ra ngoài làm nó đóng lúc 14:39:05, mở lại 14:39:06 rồi đóng lúc 14:39:18. Session gửi Enter khi nhận "1 mở", nên PATCH tới app lúc 14:39:39.025 (`sync.applied seq=772..792`, số chưa đọc trên widget từ 21 xuống 20, `widget.reload` 14:39:39.037) khi danh sách đã đóng. Operator mở lại danh sách và xác nhận sau khi đã xảy ra, không phải nhìn trong vài giây. Operator (14:40): "2' có". Script: `PASS 3a PATCH read (seq 792) applied by the app`.
- **3b** (bấm "Đã đọc" trong danh sách, server ghi nhận). `14:44:05.425 sync.queue_sent id=b6d83e8d-ca70-4f8c-ae16-afd42728442f status=204`. Script: `PASS 3b GET /items read_at set and GET /events item.read seq 795`. Operator (~14:42): "3 đã bấm, 4 y". Lần trả lời đầu "1 mở , 3 đã bấm" tới trước khi thẻ 3b tồn tại; câu "3 đã bấm" chỉ được dùng sau khi thẻ hiện.

`scripts/acceptance-widget.sh read`, run `m3-20261130T144500-37510`: `widget.intent action=read id=0eff4339-… -> widget.inbox_drained count=1 after 217 ms`, `PASS read widget tap -> inbox drained -> server item.read seq 802`. Operator (14:46): "5 đã bấm / 6 y".

Ghi chú: lúc 14:44 operator cũng tự đánh dấu đã đọc vài mục thật trong danh sách (`queue_sent` cho 807c9d65, e7e32d22, 872cce55). Đó là thao tác của operator, không ảnh hưởng kết quả. Script tự xoá các mục thử (204).

## 4. Tắt mạng, ba mục, bật lại

**Không kiểm được; operator chấp nhận.** Operator đồng ý tắt Wi-Fi ("A đồng ý"). Session bật bộ ghi log app (`log stream`) và một bộ ghi mạng (ping 1.1.1.1 mỗi 3 giây) rồi báo "sẵn sàng 4" lúc 14:48. Lúc 14:55 operator trả lời "4 xong, 3 y, 4 y", nhưng câu đó không khớp bằng chứng nào:

- Bộ ghi mạng từ 14:48:51 tới 14:55:23: 129 lần "up", 0 lần "down". Wi-Fi chưa từng tắt.
- Log app trong cùng khoảng: chỉ có hai vòng `sync.applied seq=784..803 new=0` (14:49:01 và 14:54:02), không có `popup.shown`.
- `gh run list` của workflow `Notify os-widget`: lần `workflow_dispatch` gần nhất là 06:52:57Z (lần `m5-p11-popup` của mục 1); không có lần chạy `m5-offline-*`.
- `GET /items`: không có mục `blog:m5-offline-*`.

Sau khi supervisor hỏi lại, operator (~14:58): "cho 4 xong và đi tiếp". Supervisor đọc câu này là operator chấp nhận yêu cầu 4 mà không chạy. Session ghi "không kiểm được", không ghi PASS.

Bằng chứng thay thế theo phase file: kết quả M2 với thiết bị giả bằng API, và bằng chứng app bắt kịp mọi mục bỏ lỡ sau khi máy ngủ hoặc mất mạng (M2, M3; xem "Out of scope" của [plan](../plan.md)). Test `SyncEngineTests.offlineThenOnlineBringsEveryMissedItemOnce` của Phase 1 và 7 ([macbook-install.md](macbook-install.md), mục 5) cũng phủ phần không trùng.

## 5. Thẻ từ vựng và phát âm

Bộ ghi `log stream` chạy liên tục từ 14:57:27 tới 16:14:54: 11 dòng `pronounce.play source=speech`, 0 dòng `pronounce.fallback`.

**Thẻ `vocab-cron`.** Thẻ lúc 15:40 là "possession", id `7dbe8840-a1b5-4f1a-8236-bc10e48203db`, `dedupe_key` `vocab:possession:20261130T0840`. Thân thẻ có đủ khoá FR-15: `word`, `ipa`, `pos`, `meanings` (kèm `examples`), `context`, `synonyms` (3), `antonyms` (1). Không có `audio_url`, đúng với việc dọn ở Phase 3, nên phát âm đi đường `speech`.

```text
15:40:32.602 popup.shown id=7dbe8840-a1b5-4f1a-8236-bc10e48203db others=0 latency_ms=1306
15:41:02.597 popup.closed reason=timeout
```

| Bước | Kết quả |
|---|---|
| 1. Bấm phát âm trên popup | **Operator chấp nhận, không trên thẻ `vocab-cron`.** Popup của "possession" đóng do hết giờ, không có lần bấm nào. Lần bấm trên popup duy nhất là trên thẻ thử `kind` `vocab` của yêu cầu 6 ("serendipity", `7b96b5b1-…`, `source` `acceptance-m2`): `14:57:41.733`, `14:57:43.555`, `14:57:45.094 pronounce.play source=speech`, popup đóng `14:57:48.162 reason=click`. Cùng giao diện thẻ và cùng đường phát âm, nhưng không phải thẻ `vocab-cron`. Operator (15:58): "1. b 2 y 3 y." (b là chấp nhận bằng chứng này thay vì chờ thẻ 16:40). |
| 2. Bấm phát âm trong danh sách | PASS. Danh sách mở `16:14:23.197`; `pronounce.play source=speech` lúc `16:14:25.754`, `16:14:27.078`, `16:14:27.511`, `16:14:27.669`; danh sách đóng `16:14:47.588`. Operator (~16:15), được hỏi các lần bấm 16:14:25–27 có trên thẻ "possession" và có nghe đọc từ không: "2y". Câu "2 y" lúc 15:58 không có dòng log nào đi kèm (bộ ghi không có `pronounce.play` từ 15:41 tới 15:58), nên không được tính. |
| 3. Thẻ đủ trường FR-15 | PASS. Operator (15:58), trên thẻ "possession": "3 y"; khớp các khoá của thân thẻ ở trên. |

Bằng chứng phụ: các lần bấm trong danh sách lúc `14:44:20`, `15:09:12`, `15:09:13` và `15:10:04` đều là `source=speech`, không rõ trên thẻ nào. Operator (15:09): "1 y 2 y 3y" trên một thẻ có sẵn, trước khi có thẻ 15:40.

## 6. Mục `kind` lạ

`scripts/acceptance-menu-bar.sh 6`, run `m2-20261130T145724-46465`. Supervisor quyết định chạy yêu cầu này trước yêu cầu 5 (quyết định kỹ thuật), vì thẻ từ vựng chỉ tới lúc 15:40.

```text
14:57:27.749 sync.applied seq=784..804 new=1
14:57:27.797 popup.shown id=7b96b5b1-d212-4625-88ee-dd23eac68bd7 others=0 latency_ms=969
```

Script: `PASS 6 vocab item 7b96b5b1-… shown with title and summary by the fallback view`. Operator (relay ngay sau 14:57): "6y". Mục đã tự xoá (204).

## Dọn dẹp

- Các script tự xoá mục thử của mình bằng id (`DELETE … -> 204`): năm mục `top` của yêu cầu 2, hai mục của 3a và 3b, mục `read` của widget, mục `vocab` của yêu cầu 6.
- Mục blog thử `e7e32d22-6973-4083-9bae-30f398ed84d8` (`blog:m5-p11-popup:pr`) xoá bằng token client lúc 15:58: `DELETE -> 204`. Lần chạy workflow tay không mở PR nào trong repo blog.
- `GET /items` lúc 15:58:40: 35 mục, 0 mục có `source` `acceptance-*` hoặc `dedupe_key` `blog:m5-*`. Mục thật của Hermes, blog và từ vựng không bị xoá.
- Tiến trình: hai `log stream` và vòng ping của session đã dừng (bộ ghi cuối dừng sau 16:14:54); `pgrep -fl "log stream|p11pty|acceptance-"` không trả về gì.

## Bảo mật

Không token hay giá trị Keychain nào được in ra, ghi vào báo cáo hay commit. Token chỉ được đọc vào biến của lệnh dùng nó; script ghi chúng vào file header quyền 600 trong thư mục tạm và xoá khi thoát.

## Câu hỏi chưa giải quyết

- PRD §10.4 (tắt mạng với bên gửi thật) vẫn chưa được chạy trên máy thật. Có kiểm lại sau không, hay giữ "không kiểm được; operator chấp nhận"?
- Bấm phát âm trên popup của một thẻ `vocab-cron` thật chưa được quan sát. Có cần làm lại ở thẻ kế tiếp không?
