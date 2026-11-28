---
phase: 4
title: "Script theo dõi mức dùng và đọc nền"
status: in-progress
priority: P1
effort: "3h"
dependencies: []
---

# Phase 4: Script theo dõi mức dùng và đọc nền

Vận hành. MacBook, bắt đầu ngay. Tạo API token chỉ đọc của Cloudflare là **[operator]**.

## Goal

Có một lệnh đọc mức dùng một ngày của Cloudflare Worker và Supabase, và bắt đầu đọc nền mỗi ngày từ 2026-11-28 (câu hỏi 6, D42), để tuần chính thức ở Phase 13 (7 ngày từ khi blog và Hermes đã nối vào, không chờ Mac mini) chỉ việc chạy lại lệnh và so ngưỡng (PRD §10.7, roadmap Giai đoạn 5 gạch 6).

## Context

- Hạn mức ở architecture §8 và PRD §8: Worker 100.000 request mỗi ngày, 10 ms CPU mỗi request hoặc lần chạy cron, 5 Cron Trigger mỗi tài khoản; Supabase Realtime 2 triệu message mỗi tháng, 200 kết nối đồng thời; project tạm dừng sau khoảng một tuần ít hoạt động. Hạn mức dung lượng cơ sở dữ liệu và egress của gói miễn phí Supabase chép từ trang Billing của project khi chạy phase (không ghi từ trí nhớ).
- Worker tên `os-widget` (`crates/worker/wrangler.toml`), Cron Trigger `*/5 * * * *`.
- `scripts/measure-worker.sh` đọc CPU từ telemetry Cloudflare bằng tay; `scripts/acceptance-vocab.sh` dùng `SUPABASE_DB_URL` qua biến môi trường của `psql`, không đặt trên dòng lệnh.

## Requirements

1. `scripts/usage-report.sh [YYYY-MM-DD]` (mặc định hôm qua theo UTC) in một dòng tóm tắt và vài dòng chi tiết:
   - Cloudflare, qua GraphQL Analytics API (`workersInvocationsAdaptive` lọc theo `scriptName`): request, lỗi, `exceededCpu` hay trạng thái khác `ok`, CPU p50 và p99, số lần chạy cron. Cần `CLOUDFLARE_ACCOUNT_ID` và `CLOUDFLARE_API_TOKEN` (quyền Account Analytics: Read).
   - Supabase, qua `psql` với `SUPABASE_DB_URL`: `pg_database_size`, số dòng `items`, `events`, `vocab_words`, số sự kiện tạo trong ngày.
   - Dòng cuối: `usage date=<d> worker_requests=<n> worker_errors=<n> cpu_p99_ms=<n> exceeded_cpu=<n> cron_runs=<n> db_bytes=<n> events_today=<n> verdict=<OK|WARN|FAIL>`; `WARN` khi một số vượt 50% hạn mức, `FAIL` khi vượt hạn mức hoặc `exceeded_cpu` > 0.
2. Token không bao giờ in ra hoặc đặt trên dòng lệnh; `curl` đọc header từ file chỉ user đọc được, như các script hiện có.
3. Chế độ `--input <file.json>` đọc một phản hồi GraphQL đã lưu, để test không cần mạng; mẫu ở `scripts/testdata/usage-*.json`, kết quả mong đợi ghi ở đầu script như `widget-reload-count.sh`.
4. Số Realtime (message, kết nối đỉnh) và egress không có trong hai nguồn trên: chép tay từ trang Usage của Supabase mỗi ngày vào bảng trong báo cáo.
5. `reports/usage-week.md`: ngày bắt đầu, nguồn, hạn mức (ghi nơi chép), một hàng mỗi ngày.

## Files

- Create: `scripts/usage-report.sh`, `scripts/testdata/usage-*.json`
- Create: `plans/261127-2230-m5-hoan-thien/reports/usage-week.md`

## Steps

- [x] Viết script và mẫu; `bash -n` và `shellcheck` sạch.
- [x] **[operator]** Tạo API token Cloudflare chỉ đọc Account Analytics, cất trong Keychain của MacBook (ví dụ service `os-widget-usage`, account `cloudflare-api-token`); script hướng dẫn đọc bằng `security find-generic-password -w` vào biến môi trường của phiên.
- [x] Chạy cho ngày đầu tiên (2026-11-27, đọc ngày 2026-11-28), ghi hàng đầu tiên và hạn mức vào báo cáo.
- [x] Ghi cách chạy hằng ngày (lệnh, giờ) vào báo cáo; việc đọc từng ngày sau đó do supervisor xếp, không giữ session này mở.

## Validation

- `scripts/usage-report.sh --input scripts/testdata/usage-<mẫu>.json` in đúng kết quả mong đợi.
- Một lần chạy thật trả `verdict=OK` và số request gần với ước tính "vài trăm mỗi ngày" cộng 288 lần cron (architecture §8).
- `git grep -nE 'CLOUDFLARE_API_TOKEN=[^ $"]' scripts` rỗng.

## Risks

- GraphQL của Cloudflare giữ dữ liệu theo ngày có giới hạn lịch sử ở gói miễn phí: đọc mỗi ngày, không dồn cuối tuần.
- Tên trường GraphQL khác tài liệu: script dừng với lỗi rõ ràng và in tên trường thiếu; cook sửa theo schema thật, ghi vào báo cáo.

## Rollback

Xoá script và mẫu; xoá token Cloudflare ở trang API Tokens (**[operator]**).
