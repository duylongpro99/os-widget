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
| `CLOUDFLARE_ACCOUNT_ID` | tuỳ chọn: `os-widget-usage`, `cloudflare-account-id`; thiếu thì script thử đọc qua GraphQL và đòi đúng một account (với token hiện tại cách này bị từ chối, nên cần `CLOUDFLARE_ACCOUNT_ID`) |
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
| 2026-11-27 (đọc 12:55 giờ VN ngày 2026-11-28, ngày UTC đã đủ) | 224 | 0 | 40,2 | 0 | 287 | 12.768.947 (2,4% hạn mức) | 56 | chép tay | chép tay | chép tay | WARN |

Số dòng lúc đọc: `items` 48, `events` 364, `vocab_words` 62.

Request cộng cron là 511 trên 100.000 (0,5%), mọi lần chạy đều `success`, `exceededCpu` bằng 0. Cron 287 lần thay vì 288 vì lần chạy đầu ngày nằm gần ranh giới UTC. `WARN` chỉ vì CPU p99 vượt 10 ms: nhóm `fetch` p50 18,6 ms và p99 40,2 ms, nhóm `cron` p50 8,2 ms và p99 21,7 ms. Các con số này cao hơn nhiều so với lần đo ngày 2026-11-24 trong architecture §8 (p50 2 đến 3 ms); là số thật: `cpuTimeP50` là micro giây (mô tả trường qua introspection), và đó là chi phí isolate mới khởi động vì lưu lượng thưa; xem `reports/p04-review.md`. Không có request nào bị chặn, nên cần theo dõi xu hướng trong tuần chính thức chứ chưa phải lỗi.

Tên trường GraphQL đã kiểm với phản hồi thật: dùng được `workersInvocationsAdaptive` với `sum{requests errors}`, `quantiles{cpuTimeP50 cpuTimeP99}`, `dimensions{status eventType}`; giá trị `eventType` thật là `fetch` và `cron`. Gói miễn phí ở phase này không dùng KV hay D1 nên không có hàng cho hai thứ đó.
