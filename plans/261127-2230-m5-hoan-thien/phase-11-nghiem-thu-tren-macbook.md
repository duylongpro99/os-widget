---
phase: 11
title: "Nghiệm thu PRD §10.1–10.6 trên MacBook"
status: completed
priority: P1
effort: "3h"
dependencies: [3, 6, 8, 9]
---

# Phase 11: Nghiệm thu PRD §10.1–10.6 trên MacBook

MacBook, **[operator]** (mắt người, tắt mạng, chạy workflow blog). Mở khi Phase 3, 6, 8 và 9 xong.

## Goal

Có bằng chứng cho PRD §10.1 đến §10.6 trên MacBook với bản app cuối và các bên gửi thật. Theo quyết định D37 của operator (2026-11-27: "bỏ mac mini check ra khỏi kế hoạch"), không có Mac thứ hai; "máy khác" là máy chạy bên gửi thật (runner GitHub Actions của blog, nơi chạy Hermes). Những gì chỉ máy thứ hai chứng minh được nằm ở "Out of scope" của plan.

## Context

- Script: `scripts/acceptance-menu-bar.sh` (`1`, `3`, `6`), `scripts/acceptance-widget.sh` (`2`, `read`).
- MacBook đã đạt §10.1, §10.3 (thiết bị giả bằng API), §10.6 ở M2, §10.2 ở M3, §10.5 ở M4; phase này kiểm lại trên bản có Phase 1, 2, 7 và với bên gửi thật.
- Workflow blog của Phase 8 có chạy tay (`workflow_dispatch`) với slug thử; operator chạy được từ trang GitHub hoặc app GitHub trên điện thoại, không cần MacBook có mạng.

## Requirements

| # | Kiểm trên MacBook | Bằng chứng |
|---|---|---|
| 1 | Một mục do runner GitHub Actions gửi (workflow blog, slug thử) và một mục do Hermes gửi | `popup.shown id=<id> latency_ms` ≤ 5000 cho cả hai |
| 2 | `scripts/acceptance-widget.sh 2`; và mục ở yêu cầu 1 nằm đầu widget (cả hai cỡ) và đầu danh sách | `widget.timeline … top=<id>`; operator xác nhận danh sách |
| 3 | `scripts/acceptance-menu-bar.sh 3` (3a và 3b) và `scripts/acceptance-widget.sh read` | Thiết bị kia vẫn giả bằng API với token client |
| 4 | Tắt Wi-Fi MacBook; operator chạy workflow blog ba lần với slug `m5-offline-1`, `-2`, `-3` từ điện thoại; bật Wi-Fi | `GET /items` có đúng ba mục `blog:m5-offline-<n>:pr`; danh sách hiện mỗi mục một lần; popup hiện mục mới nhất kèm "+2 mục khác" |
| 5 | Một thẻ `vocab-cron` sau Phase 3: bấm nút phát âm trên popup (hỏi trước rồi chờ thẻ, để kịp 30 giây) và trong danh sách | `pronounce.play source=speech`, không có `pronounce.fallback`; thẻ đủ trường FR-15 |
| 6 | `scripts/acceptance-menu-bar.sh 6` | PASS |

Nếu không chạy được workflow từ thiết bị khác cho mục 4: ghi "không kiểm được" và giữ kết quả M2 (thiết bị giả) cộng bằng chứng bắt kịp sau khi ngủ (M2, M3).

## Files

- Create: `plans/261127-2230-m5-hoan-thien/reports/acceptance-macbook.md`

## Steps

- [x] Gửi trước các câu hỏi cần mắt người cho supervisor.
- [x] Chạy bảng theo thứ tự; ghi đầu ra, dòng log và câu trả lời nguyên văn.
- [x] Dọn mục thử (script tự xoá; mục blog thử xoá bằng `DELETE /items/{id}` với token client; PR hoặc lần chạy thử trong repo blog do operator dọn).
- [x] Mục nào FAIL: dừng, báo supervisor kèm log; không sửa mã trong phase này.

## Kết quả

Ngày 2026-11-30, xem [acceptance-macbook.md](reports/acceptance-macbook.md). Không có FAIL. Yêu cầu 1, 2, 3, 6 PASS. Yêu cầu 4 không kiểm được (Wi-Fi không tắt), operator chấp nhận. Yêu cầu 5 PASS trong danh sách và về trường; bấm trên popup được operator chấp nhận bằng thẻ thử `kind` `vocab`. Không còn mục `acceptance-*` hay `blog:m5-*` trên server.

## Validation

- Báo cáo có PASS hoặc FAIL cho mỗi hàng.
- Không còn mục `acceptance-*` hay `blog:m5-*` trên server sau phase.

## Risks

- Chạy workflow blog từ điện thoại tạo PR hoặc lần chạy thật trong repo blog: dùng chế độ chạy tay của workflow, không mở PR thật.
- Popup đóng sau 30 giây trước khi operator trả lời: gửi câu hỏi trước (Phát hiện 2 của nghiệm thu M4).

## Rollback

Không đổi mã hay dữ liệu thật; chỉ mục thử, đã xoá.
