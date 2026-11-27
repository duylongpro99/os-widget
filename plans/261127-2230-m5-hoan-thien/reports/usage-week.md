# Theo dõi mức dùng miễn phí

Bắt đầu đọc nền: 2026-11-28 (đọc ngày 2026-11-27 UTC). Tuần chính thức bắt đầu khi blog và Hermes đã nối vào; khi đó chạy lại lệnh dưới đây và so ngưỡng.

## Lệnh đọc hằng ngày

```bash
scripts/usage-report.sh            # hôm qua theo UTC
scripts/usage-report.sh 2026-11-27 # một ngày UTC cụ thể
scripts/usage-report.sh --self-check
```

Chạy một lần mỗi ngày, sau 07:00 giờ Việt Nam (00:00 UTC đã qua) để ngày UTC trước đã đủ. Cloudflare giữ dữ liệu GraphQL theo ngày có giới hạn lịch sử ở gói miễn phí, nên đọc mỗi ngày, không dồn cuối tuần. Mã thoát 1 khi `verdict=FAIL`, 2 khi thiếu cấu hình hoặc Cloudflare trả lỗi.

Bí mật lấy từ Keychain (hoặc biến môi trường cùng tên) ngay trong lệnh, không in ra:

| Biến | Keychain (service, account) |
|---|---|
| `CLOUDFLARE_API_TOKEN` | `os-widget-usage`, `cloudflare-api-token` (token Account Analytics: Read) |
| `CLOUDFLARE_ACCOUNT_ID` | tuỳ chọn: `os-widget-usage`, `cloudflare-account-id`; thiếu thì script đọc từ `GET /accounts` và đòi đúng một account |
| `SUPABASE_DB_URL` | `os-widget-supabase-db`, `postgres` (giá trị là mật khẩu trần; script dùng session pooler của project, phiên chỉ đọc) |

## Nguồn

- Worker `os-widget`: Cloudflare GraphQL Analytics, `workersInvocationsAdaptive` (request, lỗi, trạng thái, CPU p50 và p99, số lần chạy cron).
- Supabase: `psql` chỉ đọc (kích thước cơ sở dữ liệu, số dòng, số sự kiện trong ngày).
- Chép tay mỗi ngày từ trang Usage của Supabase: Realtime message, kết nối đỉnh, egress.

## Hạn mức

| Tài nguyên | Hạn mức | Nguồn |
|---|---|---|
| Worker, request mỗi ngày (fetch cộng cron) | 100.000 | architecture §8 |
| Worker, CPU | 10 ms mỗi request hoặc lần chạy cron; `exceededCpu` phải bằng 0 | architecture §8 |
| Worker, Cron Trigger | 5 mỗi tài khoản (đang dùng 1, 288 lần mỗi ngày) | architecture §8 |
| Supabase Realtime, message | 2 triệu mỗi tháng | architecture §8 |
| Supabase Realtime, kết nối đồng thời | 200 | architecture §8 |
| Supabase, kích thước cơ sở dữ liệu | 500 MB (524.288.000 byte) | Giá trị phổ biến của gói miễn phí, **chưa chép từ trang Billing của project**: cần đối chiếu |
| Supabase, egress | chưa chép | chép từ trang Billing khi có số |

Ngưỡng của script: `WARN` khi request hoặc kích thước cơ sở dữ liệu quá 50% hạn mức, có lỗi hoặc trạng thái khác `success`, hoặc CPU p99 từ 10 ms trở lên (isolate mới khởi động đã được đo vượt 10 ms mà không bị chặn); `FAIL` khi `exceededCpu` lớn hơn 0 hoặc vượt hạn mức.

## Bảng theo ngày

| Ngày UTC | Request | Lỗi | CPU p99 (ms) | exceededCpu | Cron | DB (byte) | Sự kiện trong ngày | Realtime msg | Kết nối đỉnh | Egress | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2026-11-27 (đọc 22:33 giờ VN, ngày chưa hết) | chờ token | chờ token | chờ token | chờ token | chờ token | 12.736.179 (2,4% hạn mức) | 47 | chép tay | chép tay | chép tay | chưa có |

Số dòng lúc đọc: `items` 168, `events` 349, `vocab_words` 62.

Phần Cloudflare của hàng đầu còn thiếu: token chỉ đọc chưa có trong Keychain. Khi có token, chạy `scripts/usage-report.sh 2026-11-27` và điền các cột còn lại.
