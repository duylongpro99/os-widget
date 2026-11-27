---
phase: 3
title: "audio_url không tải được"
status: pending
priority: P3
effort: "3h"
dependencies: []
---

# Phase 3: `audio_url` không tải được

Server (CLI) và dữ liệu live. MacBook, bắt đầu khi operator đã trả lời câu hỏi 5. Bước live là **[operator]**.

## Goal

Thẻ `vocab` không còn mang `audio_url` mà app không tải được, nên nút phát âm đi thẳng tới bộ đọc hệ thống thay vì thử tải rồi rơi về dự phòng ([nghiệm thu thẻ M4](../261124-1415-m4-vocab/reports/acceptance.md), Phát hiện 1: `api.dictionaryapi.dev/media/...` trả 403, `pronounce.fallback reason=load`).

Nếu operator chọn "giữ nguyên" ở câu hỏi 5: phase chỉ làm bước 1 (kiểm lại URL hôm nay, ghi vào báo cáo) rồi đóng; Phase 13 ghi phát hiện vào architecture §6 như giới hạn đã biết.

## Context

- `crates/cli/src/ingest/dictionary.rs`: `first_audio(entries)` lấy audio đầu tiên khác rỗng, ưu tiên US, chỉ HTTPS; test `audio_prefers_us_and_gets_https`.
- `crates/cli/src/ingest/mod.rs`: luồng `ingest words` và `ingest book`, gửi lô qua `POST /vocab/words`.
- `vocab_words.entry` là `jsonb` đúng body `vocab`; schema ở `supabase/migrations/20261124000000_vocab.sql`. `vocab_upsert` ghi đè `entry` khi nạp lại.
- Gọi API tuần tự, cách nhau ít nhất 300 ms (architecture §4.4).

## Requirements

1. Bước 1, đọc lại: thử tải 5 URL audio đang có trong `vocab_words` (GET với `Range: bytes=0-1`), ghi mã trạng thái và `Content-Type` vào `reports/audio-url.md`. Nếu nay đã tải được: dừng phase, báo supervisor.
2. `ingest` chỉ giữ `audio_url` khi lần thử tải trả 200 hoặc 206 với `Content-Type` bắt đầu bằng `audio/`; không thì bỏ trường và in lý do cùng các từ bị bỏ khác. Lần thử tải dùng cùng nhịp 300 ms và cùng chính sách thử lại. Cờ `--keep-audio-unchecked` bỏ qua bước kiểm (cho test và khi mạng chậm).
3. **[operator]** Dọn live: sao lưu `vocab_words` (`\copy` ra file ngoài repo), rồi một câu `update vocab_words set entry = entry - 'audio_url' where entry->>'audio_url' like 'https://api.dictionaryapi.dev/%'` trong transaction, in số dòng trước khi commit. Không đổi `sent_at`, `added_at`.
4. Thẻ cron kế tiếp không có `audio_url`; bấm nút cho `pronounce.play source=speech`, không có `pronounce.fallback`.

## Files

- Modify: `crates/cli/src/ingest/dictionary.rs`, `crates/cli/src/ingest/mod.rs`
- Create khi cần: `crates/cli/tests/fixtures/dictionary/*`
- Create: `plans/261127-2230-m5-hoan-thien/reports/audio-url.md`

## Steps

- [ ] Bước 1, ghi báo cáo.
- [ ] Hàm kiểm audio đặt sau một trait nhỏ để unit test không gọi mạng (giả 403 HTML, 206 `audio/mpeg`, lỗi mạng).
- [ ] Test: từ có audio 403 được lưu không có `audio_url`; từ có audio 206 giữ URL; cờ `--keep-audio-unchecked` giữ URL không kiểm.
- [ ] **[operator]** Dọn live như yêu cầu 3; ghi số dòng và tên file sao lưu (không ghi chuỗi kết nối) vào báo cáo.
- [ ] Sau thẻ cron kế tiếp: dòng log `pronounce.play source=speech` khi bấm.

## Validation

- `cargo test --workspace`, `cargo clippy --workspace -- -D warnings` pass.
- `scripts/acceptance-vocab.sh <worker-url> 2` vẫn PASS (nạp lại không trùng).
- Sau dọn: `select count(*) from vocab_words where entry->>'audio_url' like 'https://api.dictionaryapi.dev/%'` là 0; số dòng `vocab_words` không đổi (62 hoặc hơn nếu đã nạp thêm).

## Risks

- API mở lại audio sau khi dọn: nạp lại một từ sẽ lấy lại URL khi kiểm thấy tải được; mất mát chỉ là audio tạm thời bị bỏ.
- Kiểm audio làm `ingest` chậm gấp đôi: chấp nhận, nạp chạy trên máy, không trong Worker.

## Rollback

Revert commit cho CLI. Dữ liệu: khôi phục `entry` từ file sao lưu bằng `update … from` theo `word`.
