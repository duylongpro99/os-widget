---
phase: 13
title: "Tuần theo dõi mức dùng và đóng Giai đoạn 5"
status: pending
priority: P1
effort: "3h"
dependencies: [4, 8, 9, 11, 12]
---

# Phase 13: Tuần theo dõi mức dùng và đóng Giai đoạn 5

**[operator]** (đọc trang Usage, quyết định đóng). Mở khi tuần chính thức (câu hỏi 6) đã đủ 7 ngày và Phase 11, 12 xong.

## Goal

Kết luận PRD §10.7 từ một tuần chạy thật trên MacBook với ba bên gửi, rồi ghi kết quả Giai đoạn 5 vào docs và đóng plan.

## Context

- `scripts/usage-report.sh` và `reports/usage-week.md` (Phase 4) có các hàng đọc mỗi ngày.
- Tuần chính thức bắt đầu ngày blog và Hermes đã nối (Phase 8, 9; `vocab_tick` đã chạy), không chờ Mac mini (D42).
- Kết quả các phase khác ở `reports/` của plan này.

## Requirements

1. Đủ 7 hàng ngày liên tiếp trong `usage-week.md` (chạy bù ngày thiếu nếu dữ liệu Cloudflare còn); chép tay Realtime và egress từ trang Usage.
2. Kết luận: mọi ngày dưới hạn mức và `exceeded_cpu` bằng 0 là đạt; ghi ngày cao nhất của mỗi số và tỉ lệ so với hạn mức; project Supabase không bị tạm dừng trong tuần.
3. Nếu một ngày `WARN` hoặc `FAIL`: dừng và hỏi (plan "Stop and ask").
4. Cập nhật `docs/roadmap.md` (mục "Kết quả" của Giai đoạn 5 với bảng bảy tiêu chí trên MacBook và phần không còn được chứng minh vì bỏ máy thứ hai, hàng A của Giai đoạn 0; phần ghi chú về máy thứ hai đã làm ở Phase 12), `docs/architecture.md` (§8 mức dùng đo được, §9 kết quả A và trạng thái báo lỗi, phát âm khi `audio_url` bị bỏ), `docs/prd.md` (trạng thái tài liệu).
5. Đặt `status: completed` cho plan và mọi phase đã xong; ghi phần còn mở (nếu có) vào plan.md.

## Files

- Modify: `plans/261127-2230-m5-hoan-thien/reports/usage-week.md`
- Modify: `docs/roadmap.md`, `docs/architecture.md`, `docs/prd.md`
- Modify: `plans/261127-2230-m5-hoan-thien/plan.md` và frontmatter các phase

## Steps

- [ ] Yêu cầu 1 đến 3.
- [ ] Yêu cầu 4; kiểm mọi con số trong docs khớp báo cáo.
- [ ] `cargo test --workspace`, `cargo clippy --workspace -- -D warnings`, `swift test`, `scripts/acceptance-server.sh` lần cuối.
- [ ] Yêu cầu 5; báo supervisor để push `main` (quyết định của operator: push sau mỗi milestone được nghiệm thu).

## Validation

- Bảng bảy tiêu chí trong roadmap có bằng chứng trên MacBook, mỗi ô trỏ tới báo cáo; phần không chứng minh được ghi rõ.
- `git grep -n "Hoãn sang Giai đoạn 5\|Còn chờ" docs/roadmap.md` chỉ còn những gì cố ý để lại, có lý do.

## Risks

- Tuần bị gián đoạn (MacBook tắt hoặc một bên gửi ngừng nhiều ngày): kéo dài tuần, không tính ngày thiếu.

## Rollback

Revert commit tài liệu.
