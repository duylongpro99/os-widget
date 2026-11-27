---
phase: 11
title: "Nghiệm thu PRD §10.1–10.6 trên hai máy"
status: pending
priority: P1
effort: "4h"
dependencies: [7, 10]
---

# Phase 11: Nghiệm thu PRD §10.1–10.6 trên hai máy

**[Mac mini]**, **[operator]** (mắt người, tắt mạng). Mở khi Phase 7 và 10 xong. Mục bên gửi cần Phase 8 và 9.

## Goal

Có bằng chứng cho PRD §10.1 đến §10.6 trên MacBook và Mac mini, gồm các mục hoãn từ M2 (§10.4 với máy thứ hai thật) và M3 (thao tác trong widget đồng bộ sang Mac mini).

## Context

- Script: `scripts/acceptance-two-macs.sh` (Phase 10), `scripts/acceptance-menu-bar.sh 4` và `6`, `scripts/acceptance-widget.sh 2`.
- MacBook đã đạt §10.5 (M4) và §10.6 (M2); Mac mini chưa.
- Báo lỗi server và token (Phase 1) đã kiểm trên MacBook ở Phase 6.

## Requirements

| # | Kiểm | Chiều |
|---|---|---|
| 1 | `acceptance-two-macs.sh 1` | B = Mac mini publish, A = MacBook popup; rồi đảo |
| 2 | `acceptance-two-macs.sh 2` | cả hai máy |
| 3 | `acceptance-two-macs.sh 3` | đọc trên MacBook tới Mac mini; rồi đảo |
| 3w | `acceptance-two-macs.sh widget-read` | bấm widget MacBook tới Mac mini; rồi đảo |
| 4 | `acceptance-menu-bar.sh 4` | chạy trên MacBook, Mac mini publish; rồi chạy trên Mac mini, MacBook publish |
| 5 | Thẻ `vocab`: publish tay một thẻ đủ trường có `audio_url` tải được và chờ một thẻ cron; bấm nút phát âm trên popup và danh sách của Mac mini | Mac mini |
| 6 | `acceptance-menu-bar.sh 6` | Mac mini |
| Bên gửi | Một mục thật của `cris-blog` và một của `hermes` hiện trên cả hai máy (từ Phase 8, 9 hoặc lần chạy kế tiếp) | cả hai máy |
| Lỗi | Token sai trên Mac mini (như Phase 6, yêu cầu 3) | Mac mini |
| Poll | Khoảng giữa các `sync.start` do poll trên Mac mini khi máy thức (một giờ log) | Mac mini |

## Files

- Create: `plans/261127-2230-m5-hoan-thien/reports/acceptance-two-macs.md`

## Steps

- [ ] Gửi trước các câu hỏi cần mắt người cho supervisor; ở §10.5 hỏi trước rồi mới publish để kịp bấm trên popup trước 30 giây (Phát hiện 2 của nghiệm thu M4).
- [ ] Chạy bảng trên theo thứ tự; ghi đầu ra, dòng log và câu trả lời nguyên văn.
- [ ] Mục nào FAIL: dừng, báo supervisor kèm log; không sửa mã trong phase này.

## Validation

- Báo cáo có một hàng PASS hoặc FAIL cho mỗi ô của bảng, theo từng chiều.
- Không còn mục `acceptance-*` trên server sau phase.
- Khoảng poll khi Mac mini thức khoảng 300 giây; nếu thưa hơn rõ rệt khi thức, ghi lại và báo (mở việc mới, xem plan "Out of scope").

## Risks

- §10.4 cần tắt mạng máy đang kiểm trong khi máy kia vẫn có mạng: hai máy cùng Wi-Fi nhưng chỉ tắt Wi-Fi một máy; Mac mini có Ethernet thì rút cáp.
- Mac mini ngủ giữa chừng: tắt ngủ trong lúc kiểm (`caffeinate`), bật lại sau.

## Rollback

Không đổi mã hay dữ liệu thật; chỉ mục thử, đã tự xoá.
