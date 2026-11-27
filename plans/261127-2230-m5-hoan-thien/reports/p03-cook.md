# Báo cáo cook: `audio_url` không tải được

Branch `ingest-check-audio-url`, worktree `/Users/onedayin20902/personal/os-widget-wt/ingest-check-audio-url`. Chi tiết đọc lại và dọn live ở [audio-url.md](audio-url.md).

## Đã làm
- `crates/cli/src/ingest/dictionary.rs`: trait `AudioProbe` (closure `FnMut(&str) -> Probed` tự thoả trait, để test không gọi mạng); `Dictionary::check_audio` dùng chung nhịp 300 ms và chính sách thử lại với `lookup`; giữ URL khi 200/206 và `Content-Type` `audio/*`, không thì trả lý do (`audio HTTP 403 text/html; …`, `audio error: …`); `http_audio_probe()` là GET thật với `Range: bytes=0-1`, chỉ đọc mã và `Content-Type`.
- `crates/cli/src/ingest/mod.rs`: `run_words` và `run_candidates` nhận `Option<&mut dyn AudioProbe>`; audio không tải được thì bỏ `audio_url`, in `no audio <từ> <lý do>`, từ vẫn được lưu và không tính vào `skipped`.
- `crates/cli/src/main.rs` (phần parse tham số CLI): cờ `--keep-audio-unchecked` cho `ingest words` và `ingest book`.
- Không cần fixture mới: test dùng `serendipity.json` có sẵn (có audio `-us.mp3`).

## Kiểm
- `cargo test --workspace`: 197 → 206 pass (thêm 9 test: 6 cho `check_audio` gồm 403 HTML, 206 `audio/mpeg`, 200 không phải audio, lỗi mạng, thử lại 429/503, nhịp 300 ms sau lookup; 3 cho luồng nạp gồm 403 lưu không `audio_url`, 206 giữ URL, `--keep-audio-unchecked` giữ URL không kiểm). Test parse cờ được thêm vào test có sẵn của `main.rs`.
- Test mới không biên dịch trên mã cũ (API mới). Đã kiểm bằng đột biến: bỏ dòng xoá `audio_url`, bỏ điều kiện cờ, và chấp nhận mọi 2xx thì 3 test fail; khôi phục thì pass.
- `cargo clippy --workspace -- -D warnings`: sạch. `cargo fmt --all --check`: sạch. `--all-targets` báo `type_complexity` ở helper test `scripted` có sẵn từ trước, không do thay đổi này.
- Chạy thật `ingest words - --dry-run` với `candid`: `no audio candid audio HTTP 404 text/html`; thêm `--keep-audio-unchecked` thì body giữ URL.
- Grep diff và báo cáo: không có `sb_secret_`, `eyJhbGci`, `postgres://`, `Bearer` kèm token dài.
- Không để lại tiến trình nào.

## Live
Sao lưu `~/Backups/os-widget/vocab_words-20261127-223451.csv`; 54 dòng cần đổi, 54 dòng đã đổi; sau đó 0 URL dictionaryapi.dev, vẫn 62 từ, `sent_at`/`added_at` không đổi. Mật khẩu DB lấy từ Keychain trong lệnh, không in ra.

## Lệch so với phase
- Câu update được bọc `with u as (update … returning 1) select count(*)` để lấy số dòng đổi trong cùng transaction; điều kiện và phép bỏ khoá giống hệt phase.
- Lần chạy dọn đầu tiên lỗi cú pháp ở khối kiểm `DO $$` (psql không thay biến trong `$$`), transaction không commit; đã xác nhận dữ liệu không đổi rồi chạy lại với `\if`.
- `scripts/acceptance-vocab.sh <worker-url> 2` chưa chạy lại (ghi dữ liệu live, ngoài quyền của brief). Định dạng `stored N, skipped M` không đổi nên tiêu chí vẫn khớp.
- Yêu cầu 4 (thẻ cron, `source=speech`) để phase 6.
