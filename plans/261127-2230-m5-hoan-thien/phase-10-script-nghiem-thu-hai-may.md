---
phase: 10
title: "Script nghiệm thu hai máy"
status: pending
priority: P1
effort: "3h"
dependencies: []
---

# Phase 10: Script nghiệm thu hai máy

Script. MacBook, bắt đầu ngay (chạy thử với máy thứ hai giả bằng chính MacBook và API); chạy thật ở Phase 11.

## Goal

Một script chạy trên một máy kiểm PRD §10.1, §10.2 và §10.3 với máy kia là Mac thật có app, theo cả hai chiều, và gọi lại `scripts/acceptance-menu-bar.sh 4` và `6` như cũ.

## Context

- `scripts/acceptance-menu-bar.sh`: `1` publish từ chính máy này; `3` giả máy thứ hai bằng `PATCH` với token client; `4` in lệnh `os-widget publish` cho máy khác và chờ operator; đọc log máy này; mục thử `source` `acceptance-m2`, `ttl 3600`, tự xoá; câu trả lời y/n đọc từ tty.
- `scripts/acceptance-widget.sh`: `2` đo từ `sync.applied` tới `widget.timeline … top=<id>`; `read` kiểm bấm trên widget tới server; `OPERATOR_INPUT` cho phép một session khác chuyển câu trả lời.
- Log: subsystem `local.oswidget.app`, category `popup`, `sync`, `widget` (architecture §6).
- Cách nối tới máy kia theo câu hỏi 1.

## Requirements

1. `scripts/acceptance-two-macs.sh <1|2|3|widget-read|all>`, chạy trên máy A; máy B là máy kia. Biến môi trường như các script hiện có (`PUBLISH_TOKEN`, `CLIENT_TOKEN`, `OS_WIDGET_SERVER`) cộng `OTHER_SSH` (tên host SSH của máy B, tuỳ chọn) và `OTHER_NAME` (nhãn trong báo cáo).
2. Có `OTHER_SSH`: script chạy `os-widget publish` trên máy B qua SSH (token chuyển qua stdin hoặc lấy từ Keychain của máy B, không qua dòng lệnh) và đọc log máy B bằng `ssh … log show`. Không có: in lệnh cho operator chạy trên máy B và hỏi y/n, như `check_4`.
3. `1`: mục publish trên máy B; `popup.shown id=<id> latency_ms` trên máy A ≤ 5000.
4. `2`: cùng mục ở đầu widget (`widget.timeline … top=<id>`, cả hai cỡ) và đầu danh sách (hỏi operator) trên máy A; có `OTHER_SSH` thì đo luôn trên máy B.
5. `3`: operator bấm đã đọc trong danh sách trên máy A; máy B có `sync.applied` sau `item.read` và mục hiện đã đọc (log `widget.timeline unread` giảm, hỏi operator); `GET /events` có `item.read`.
6. `widget-read`: như `3` nhưng bấm trên widget của máy A (`widget.intent action=read`), kiểm trạng thái tới máy B (mục hoãn từ M3).
7. Mục thử `source` `acceptance-m5`, `ttl 3600`, `dedupe_key` theo lần chạy, xoá khi kết thúc kể cả khi dừng sớm. In PASS hoặc FAIL từng tiêu chí, thoát 1 khi có FAIL. Không in token.

## Files

- Create: `scripts/acceptance-two-macs.sh`

## Steps

- [ ] Dùng lại hàm chung bằng cách chép tối thiểu (các script hiện có không có thư viện chung; không tách thư viện chỉ cho phase này).
- [ ] Chạy thử trên MacBook với `OTHER_SSH=localhost` nếu Remote Login bật, hoặc chế độ in lệnh và chạy lệnh trên chính MacBook, để kiểm luồng (A và B cùng một app thì chỉ chứng minh script, không chứng minh tiêu chí).
- [ ] `bash -n`, `shellcheck` sạch.

## Validation

- Lần chạy thử in PASS cho `1`, `2`, `3`, `widget-read` ở chế độ thử, và không còn mục `acceptance-m5` trên server sau đó.
- `git grep -nE 'echo .*TOKEN|set -x' scripts/acceptance-two-macs.sh` rỗng.

## Risks

- Đồng hồ hai máy lệch làm `latency_ms` sai: `latency_ms` do app máy A tính từ `created_at` của server, không phụ thuộc máy B; ghi `sntp` lệch của máy A trong đầu ra.
- `log show` qua SSH chậm: lọc theo `--start` và predicate hẹp.

## Rollback

Xoá script.
