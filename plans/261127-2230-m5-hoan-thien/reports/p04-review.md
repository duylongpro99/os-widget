# Review: script theo dõi mức dùng

Nhánh `usage-report` (đầu 7b250b1 trước review), so với `main` db1ab1a. Phạm vi: `scripts/usage-report.sh`, ba mẫu `scripts/testdata/usage-*.json`, hai báo cáo.

## Kết luận

Script đúng với phase; có ba lỗi nhỏ đã sửa trên nhánh. Số CPU 18,6 ms là số thật nhưng là chi phí isolate mới khởi động, không phải hồi quy; không có request nào bị chặn.

## Phát hiện

| # | Mức | Phát hiện | Xử lý |
|---|---|---|---|
| 1 | Quan trọng | Mật khẩu DB được truyền qua `env PGPASSWORD=... psql`, nên nằm trên dòng lệnh của tiến trình `env` trong chốc lát (thấy được bằng `ps`), trái yêu cầu 2 của phase. | Sửa ở 85f27f7: `export` trong subshell rồi chạy `psql`. |
| 2 | Vừa | Khi `psql` lỗi, `set -e` thoát ngay và không in số Cloudflare; ngược lại Cloudflare lỗi vẫn in dòng DB. Một nguồn hỏng che nguồn kia. | Sửa ở 85f27f7: lỗi DB in `na`, chạy tiếp Cloudflare, in dòng tóm tắt rồi thoát mã 2. Đã thử với URL giả tới cổng đóng: ra đủ số Cloudflare, `db_bytes=na`. |
| 3 | Nhỏ | Ví dụ đầu file liệt kê `fetch` trước `cron`, trong khi script in `cron` trước (sắp theo tên). | Sửa ở 80a13dd. |
| 4 | Nhỏ | Báo cáo ghi account ID đọc từ `GET /accounts`; mã đọc qua GraphQL, và với token hiện tại cách đó bị Cloudflare từ chối (`not authorized for that account`). Chạy thường ngày không bị ảnh hưởng vì account ID có trong Keychain. | Sửa lời trong hai báo cáo; mã giữ nguyên, lỗi báo rõ "đặt CLOUDFLARE_ACCOUNT_ID". |

Đã kiểm, không có vấn đề:
- Truy vấn GraphQL khớp phase: `workersInvocationsAdaptive` lọc `scriptName` và khoảng `datetime`, `sum{requests errors}`, `quantiles{cpuTimeP50 cpuTimeP99}`, `dimensions{status eventType}`; thiếu trường thì script dừng và in tên trường. Truy vấn SQL gồm `pg_database_size`, số dòng ba bảng, sự kiện trong ngày; phiên `default_transaction_read_only=on`.
- Ngưỡng: `FAIL` khi `exceededCpu` > 0 hoặc vượt 100.000 request mỗi ngày hoặc 500 MB; `WARN` khi quá 50%, có lỗi, trạng thái khác `success`, hoặc CPU p99 từ 10 ms. Điều kiện CPU p99 là bổ sung có chủ đích, được ghi ở đầu script. Hạn mức 500 MB vẫn chưa đối chiếu với trang Billing (đã ghi trong `usage-week.md`).
- Bí mật: không có `set -x`, không in biến chứa token, mật khẩu hay account ID; file header chế độ 0600 trong thư mục 0700 và bị xoá khi thoát; `curl` đọc header bằng `-H @file`; `unset SUPABASE_DB_URL` sau khi tách.

## Kiểm CPU (chỉ đọc)

- Đơn vị: introspection GraphQL của Cloudflare cho `cpuTimeP50` là "CPU time 50th percentile - microseconds", `cpuTimeP99` tương tự. Phép chia 1000 trong script đúng.
- `measure-worker.sh` không dùng được: nó gửi `POST /items`, tức là ghi. Thay vào đó tôi đọc `cpuTimeUs` chia `requests` (CPU trung bình thật) và so với các ngày trước, theo nhóm `fetch`:

| Ngày UTC | Request | p50 (ms) | p99 (ms) | Trung bình (ms) |
|---|---|---|---|---|
| 2026-11-24 | 1085 | 1,7 | 32,1 | 5,9 |
| 2026-11-25 | 234 | 16,5 | 40,3 | 16,9 |
| 2026-11-26 | 231 | 17,2 | 35,1 | 17,7 |
| 2026-11-27 | 224 | 18,6 | 40,2 | 19,2 |

Nhóm `cron` ổn định: p50 6,7 đến 8,2 ms, p99 17 đến 23 ms.

- 18,6 ms là số thật, và trung bình trùng với p50, nên không phải nhiễu của phân vị. Nguyên nhân khớp với dữ liệu: ngày 24 có khoảng 1000 request dồn từ lần đo tải nên đa số trúng isolate đã nóng (p50 1,7 ms); từ ngày 25 chỉ còn khoảng 230 request thưa trong ngày, gần như mỗi request trúng isolate mới, và architecture §8 đã ghi isolate mới tốn 16 đến 21 ms. Đây là chi phí khởi động chứ không phải đường xử lý chậm đi. Tôi chưa chứng minh bằng đếm isolate; kết luận dựa trên khớp số liệu.
- Hạn mức 10 ms: p99 40 ms và p50 trên 16 ms đã vượt 10 ms nhiều ngày liền, mà `exceededCpu` vẫn 0 và mọi request đều `success`. Nên cách Cloudflare tính hoặc áp 10 ms trên gói này không cắt các lần khởi động nguội như số `cpuTime` cho thấy. Rủi ro hiện tại thấp, nhưng không nên dựa vào điều đó mãi.
- Việc nên theo dõi, không sửa Worker ở phase này: nếu `exceededCpu` xuất hiện trong tuần chính thức, đo lại khởi động nguội của Worker (kích thước Wasm, khởi tạo) hoặc giữ isolate nóng. Cron đã giữ isolate nóng 5 phút một lần nhưng không đủ cho request thưa của app.

## Kiểm sau sửa trên nhánh

`bash -n` và `shellcheck` sạch; `--self-check` 3/3 PASS; `--input usage-ok.json` đúng ví dụ đầu file; chạy thật ngày 2026-11-27 ra đúng dòng tóm tắt (`verdict=WARN` vì CPU p99); chạy với DB hỏng ra đủ số Cloudflare.

## Trạng thái phase

Phase file không có trạng thái "script xong, đang đọc nền". Các bước của phase đã đánh dấu xong, trạng thái để `in-progress` (phase file và bảng ở `plan.md`); phase đóng sau các lần đọc hằng ngày.

## Câu hỏi còn mở

- Mật khẩu DB bị in ra bảng điều khiển phiên cook (ghi trong `p04-cook.md`): operator quyết định có xoay hay không.
- Hạn mức dung lượng DB 500 MB và egress chưa chép từ trang Billing.
