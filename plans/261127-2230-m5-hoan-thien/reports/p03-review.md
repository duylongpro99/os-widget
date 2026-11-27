# Review: `audio_url` không tải được

Branch `ingest-check-audio-url` (head `c3846cb`, gốc `069fd95`), review ngày 2026-11-27. Kết luận: **đạt, không có phát hiện cần sửa**. Phase 3 đánh dấu Completed; yêu cầu 4 (thẻ cron với `source=speech`) chuyển sang phase 6 theo quyết định của supervisor.

## Đối chiếu yêu cầu

| Yêu cầu | Kết quả | Bằng chứng |
|---|---|---|
| 1. Đọc lại 5 URL | Đạt | `reports/audio-url.md`: 5 URL đều 403 `text/html`. |
| 2. Chỉ giữ URL trả 200/206 với `audio/*`; in lý do; cùng nhịp 300 ms và chính sách thử lại | Đạt | `Dictionary::check_audio` dùng chung `pace()` và `RETRY_WAITS` với `lookup`; lỗi mạng không thử lại, giống `lookup` (`SkipReason::DictionaryUnreachable`). Từ vẫn được lưu, không tính vào `skipped`. |
| 2. Cờ `--keep-audio-unchecked` cho cả hai lệnh | Đạt | `WordsArgs` và `BookArgs` trong `crates/cli/src/main.rs`; test parse cho cả hai; `audio_check` trả `None` khi bật cờ. |
| 3. Dọn live | Đạt (cook làm, D41 "A") | Đếm lại chỉ đọc (dưới đây). |
| 4. Thẻ cron và `pronounce.play source=speech` | Chuyển phase 6 | Supervisor chấp nhận. |

## Điểm đã kiểm

- **Unit test không gọi mạng.** `AudioProbe` là trait; closure `FnMut(&str) -> Probed` thoả trait. Test ở `dictionary.rs` và `mod.rs` dùng probe giả; probe thật (`http_audio_probe`) chỉ được tạo trong `words()` và `book()`.
- **Probe thật có timeout và không tải cả file.** `timeout_global(30 s)` như `http_fetch`; `Range: bytes=0-1`; chỉ đọc mã và `Content-Type`, body không được đọc, response bị drop nên nếu server bỏ qua `Range` thì kết nối đóng mà không tải tiếp.
- **Test thật.** 9 test mới: 403 HTML, 206 `audio/mpeg` và 200 `Audio/MPEG`, 200 không phải audio và 206 thiếu `Content-Type`, lỗi mạng không thử lại, 429/503 thử lại sau 1 s và 2 s rồi bỏ sau 4 lần, nhịp 300 ms sau một lookup; luồng nạp: 403 lưu không `audio_url` và chỉ probe từ có audio, 206 giữ URL, `--keep-audio-unchecked` không probe.
- **Đột biến của review.** Bỏ điều kiện `if is_audio` ở `200 | 206 if is_audio => return Ok(())`: `cargo test -p cli` cho 113 pass, 1 fail (`audio_that_loads_but_is_not_audio_is_refused`). Khôi phục thì pass.
- **JSON `null` của `audio_url`** (8 dòng live). Worker: `vocab_tick` đưa `entry` nguyên vẹn làm body; crate `envelope` đọc `audio_url: Option<String>` nên `null` và thiếu khoá đều là `None` (test `crates/envelope/tests/parse.rs` có `"audio_url": null`). App: `VocabContent` dùng `nonBlank(body["audio_url"])`, `null` không có `stringValue` nên ra `nil`, giống thiếu khoá; `PronunciationSource.choose(…, audioURL: nil)` là `.speech` (fixture `items.json` có `"audio_url": null`). Hai trường hợp được xử lý như nhau; không cần đổi dữ liệu.
- **Nhỏ, không sửa.** `cargo clippy --all-targets` báo `type_complexity` ở helper test `scripted` có từ trước nhánh; ngoài lệnh kiểm của phase (`cargo clippy --workspace -- -D warnings` sạch).

## Live (chỉ đọc, 2026-11-27 khoảng 22:50)

Một transaction `read only` qua session pooler, mật khẩu lấy từ Keychain trong lệnh, không in ra: 62 dòng `vocab_words`; 0 `audio_url` của `api.dictionaryapi.dev`; 0 `audio_url` khác `null`; 8 dòng có khoá `audio_url` mang JSON `null`. Khớp báo cáo của cook.

## Lệch của cook

Bốn lệch trong `p03-cook.md` (update bọc CTE để đếm, lần chạy đầu lỗi cú pháp không commit, `acceptance-vocab.sh 2` chưa chạy lại vì ghi live, yêu cầu 4 để phase 6) đã được supervisor chấp nhận; review xác nhận dữ liệu live đúng như báo cáo.
