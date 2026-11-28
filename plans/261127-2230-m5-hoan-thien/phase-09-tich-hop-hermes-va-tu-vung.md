---
phase: 9
title: "Tích hợp Hermes và bộ sinh từ vựng"
status: completed
priority: P2
effort: "4h"
dependencies: []
---

# Phase 9: Tích hợp Hermes và bộ sinh từ vựng

Bên gửi thật S3 và S2 (PRD §5). Sửa `~/.hermes` là **[operator]**. Bắt đầu khi operator đã trả lời câu hỏi 3 và 4.

## Goal

Hermes gửi thông báo vào os-widget bằng đường publish chung, và bộ sinh từ vựng được xác nhận là một bên gửi đang chạy đúng cấu hình.

## Context

Đọc (chỉ đọc, chỉ tên file) trong `~/.hermes` khi viết plan:

- Hermes là agent cá nhân chạy cùng lõi qua CLI, gateway nhắn tin và cron (`~/.hermes/hermes-agent/AGENTS.md`). Cron job nằm trong `~/.hermes/cron/jobs.json`; mỗi job có `deliver` (ví dụ `discord:<channel>`), và các trường `script`, `no_agent`, `skills`, `workdir`. Có thư mục `~/.hermes/skills`, `~/.hermes/hooks`, gateway với nền tảng `webhook` (`gateway/platforms/webhook*.py`, `cron/scheduler_delivery.py`).
- `~/.hermes/.env` chứa secret: không đọc nội dung, chỉ thêm biến khi operator duyệt.
- Chưa rõ điểm nối nào gửi được một request tuỳ ý sau mỗi lần job chạy; vì vậy bước đầu của phase là đọc, không sửa.
- Bộ sinh từ vựng: Cron Trigger `*/5 * * * *` gọi `vocab_tick` (architecture §4.4), `source` `vocab-cron`; live: 62 từ, `vocab_interval_minutes` 60, `vocab_priority` `normal`, `vocab_when_exhausted` `rotate`.

## Requirements

1. Đọc mã Hermes (không chạy, không sửa) để tìm điểm nối: skill gọi lệnh shell, trường `script` của cron job, hook sau khi gửi, hoặc nền tảng `webhook`. Trình supervisor một đề xuất cụ thể (file nào, thêm gì) kèm phương án dự phòng.
2. Theo câu hỏi 3 (đề xuất): Hermes gọi `os-widget publish --source hermes --title <tên job> --summary <dòng đầu kết quả> [--link <url>] --dedupe-key hermes:<job>:<run>`; CLI cài trên máy chạy Hermes; `OS_WIDGET_SERVER` và `OS_WIDGET_PUBLISH_TOKEN` trong `~/.hermes/.env`. Chỉ các job operator chọn.
3. **[operator]** Áp thay đổi vào `~/.hermes`; sao lưu `cron/jobs.json` trước khi sửa (Hermes có `.curator_backups` và `backups`, dùng cách sao lưu của Hermes nếu có).
4. Kiểm đầu-cuối: chạy một job đã chọn một lần (cách chạy tay của Hermes); `GET /items` có đúng một mục `source` `hermes`; chạy lại cùng lần chạy không trùng; popup hiện trên MacBook.
5. Bộ sinh từ vựng (câu hỏi 4, đề xuất): đọc `settings` live (chỉ đọc) và đếm mục `vocab-cron` của 24 giờ gần nhất qua `GET /items`; khớp 60 phút; ghi vào báo cáo. Không đổi `settings`.

## Files

- Ngoài repo này, **[operator]**: file trong `~/.hermes` theo đề xuất ở yêu cầu 1.
- Create: `plans/261127-2230-m5-hoan-thien/reports/producer-hermes-vocab.md` (điểm nối, đề xuất, câu trả lời của operator, kết quả kiểm; không ghi token hay nội dung `.env`).

## Steps

- [x] Yêu cầu 1; trình đề xuất; chờ supervisor.
- [x] **[operator]** Yêu cầu 2 và 3.
- [x] Yêu cầu 4 và 5. Mục `hermes` là thông báo thật, giữ nguyên; xoá là quyết định của operator.

## Validation

- Báo cáo có `id` mục `hermes`, dòng `popup.shown` trên MacBook và số thẻ `vocab-cron` mỗi giờ.
- `grep -c OS_WIDGET_PUBLISH_TOKEN ~/.hermes/.env` là 1 (chỉ đếm, không in giá trị).

## Risks

- Hermes chạy cron trong tiến trình gateway lâu dài: biến mới trong `.env` cần khởi động lại gateway; hỏi operator trước.
- Một job chạy dày làm nhiều popup: dùng `priority` `low` cho job đó hoặc tắt popup theo loại không được (cùng `notification`); đề xuất chọn job thưa, và ghi tuỳ chọn `--priority low`.
- Hermes ở máy khác MacBook (PRD S3 nói "ở máy khác"): khi đó CLI và token cài ở máy đó; câu hỏi 3 chốt nơi chạy.

## Rollback

**[operator]** Khôi phục `cron/jobs.json` hoặc file đã sửa từ bản sao lưu, xoá hai biến khỏi `.env`, khởi động lại gateway.
