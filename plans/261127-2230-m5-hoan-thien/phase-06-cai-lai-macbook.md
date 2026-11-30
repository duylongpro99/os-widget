---
phase: 6
title: "Cài lại MacBook và kiểm báo lỗi, circuit breaker, \"+N\""
status: completed
priority: P1
effort: "2h"
dependencies: [1, 2, 5, 7]
---

# Phase 6: Cài lại MacBook và kiểm báo lỗi, circuit breaker, "+N"

MacBook, **[operator]** (cài app, đổi cấu hình tạm, mắt người). Mở khi Phase 1, 2 và 7 đã merge và Phase 5 đã chọn nhánh "A đạt" hoặc "app không mở".

## Goal

MacBook chạy bản có Phase 1, 2 và 7, và các thay đổi đó được kiểm trên app thật. Bản này là bản dùng hằng ngày và được nghiệm thu ở Phase 11.

## Context

- Cách cài: nhánh "A đạt" theo `apps/macos/README.md` (build Release ký Personal Team rồi copy vào `/Applications`); nhánh "app không mở" bằng `scripts/build-install-macos.sh` của Phase 5.
- Bản build trong derived data từng được đăng ký thành widget thứ hai cùng bundle id (roadmap Giai đoạn 3): gỡ trước khi kiểm widget.
- Câu chữ và ngưỡng báo lỗi theo câu hỏi 7.

## Requirements

1. Cài từ commit `main` đã có Phase 1, 2 và 7; ghi commit, giờ cài, một widget đăng ký (`pluginkit -m -i local.oswidget.app.widget`).
2. `scripts/acceptance-menu-bar.sh 1` và `scripts/acceptance-widget.sh 2` PASS (không hồi quy).
3. Token sai: trong Cài đặt, đổi token client sang một chuỗi sai (giữ token thật ở Keychain bằng cách chép tạm ra chỗ operator chọn, không qua session); trong một vòng sync, icon cảnh báo, menu ghi token sai, log `sync.status state=auth_failed`; đặt lại token thật thì về `ok`.
4. Server không phản hồi: đổi URL Worker sang một host không trả lời (ví dụ `https://os-widget-down.invalid`) trong khi máy có mạng; sau khoảng 2 phút có `sync.status state=server_unreachable` và cảnh báo; đặt lại URL thì về `ok`. Đây là cách giả lập trên máy, không đụng Worker live.
5. Ngoại tuyến: tắt Wi-Fi; menu ghi "Ngoại tuyến", icon không cảnh báo.
6. "+N": publish 3 mục trong vài giây (popup hiện "+2 mục khác"), xoá một mục trong danh sách khi popup còn mở: nút thành "+1"; publish lại cùng `dedupe_key` không tăng số.
7. Circuit breaker (Phase 7): giữ URL sai của yêu cầu 4 thêm 10 phút; log có `sync.circuit state=open` sau 5 vòng hỏng, các lần thử sau đó cách nhau khoảng 30, 60, 120 … giây (có jitter), không quá 10 request mỗi phút; menu ghi giờ thử lại; "Thử lại ngay" chạy đúng một vòng; đặt lại URL thì `state=closed`.

## Files

- Create: `plans/261127-2230-m5-hoan-thien/reports/macbook-install.md`

## Steps

- [x] Gửi trước các câu hỏi cần mắt người cho supervisor, rồi mới publish (popup đóng sau 30 giây).
- [x] Cài, yêu cầu 1 và 2.
- [x] Yêu cầu 3 đến 7, ghi dòng log và câu trả lời của operator nguyên văn. Kết quả ở [macbook-install.md](reports/macbook-install.md): cài `f443b5e` lúc 2026-11-30 10:35:54; 1, 2, 3, 4, 6, 7 đạt; 5 không chạy trên máy thật, operator chấp nhận ("approce yêu cầu này luôn nhé", 11:33).

## Validation

- Báo cáo có kết quả từng yêu cầu kèm dòng log (`sync.status`, `popup.shown … others=…`).
- Sau phase, `GET /items` không còn mục thử (script tự xoá; mục publish tay xoá ở cuối).

## Risks

- Quên đặt lại token hoặc URL: bước cuối của phase là `scripts/acceptance-menu-bar.sh 1` PASS, chứng minh cấu hình thật đã về.
- Đổi cấu hình làm socket Realtime join lại (đã thấy ở M2, vô hại).

## Rollback

Cài lại bản `947feae` theo `apps/macos/README.md`.
