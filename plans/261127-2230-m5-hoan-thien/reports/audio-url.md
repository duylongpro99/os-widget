# `audio_url` không tải được: đọc lại, kiểm khi nạp, dọn live

**Kết quả.** URL audio của `api.dictionaryapi.dev` vẫn không tải được (403 HTML). `ingest` nay chỉ giữ `audio_url` tải được dưới dạng audio. Dọn live xong ngày 2026-11-27 lúc 22:35 (Asia/Saigon): 54 dòng bỏ `audio_url`, còn 0 URL của dictionaryapi.dev, vẫn 62 từ, `sent_at` và `added_at` không đổi.

## Bước 1: đọc lại (22:33)

Năm URL audio đầu tiên (theo `word`) trong `vocab_words`, mỗi URL một `GET` với `Range: bytes=0-1` bằng `curl`, cách nhau 300 ms:

| URL | Mã | `Content-Type` |
|---|---|---|
| `https://api.dictionaryapi.dev/media/pronunciations/en/affect-1-au.mp3` | 403 | `text/html; charset=UTF-8` |
| `https://api.dictionaryapi.dev/media/pronunciations/en/agreed-us.mp3` | 403 | `text/html; charset=UTF-8` |
| `https://api.dictionaryapi.dev/media/pronunciations/en/ambiguous-us.mp3` | 403 | `text/html; charset=UTF-8` |
| `https://api.dictionaryapi.dev/media/pronunciations/en/assure-us.mp3` | 403 | `text/html; charset=UTF-8` |
| `https://api.dictionaryapi.dev/media/pronunciations/en/beauty-us.mp3` | 403 | `text/html; charset=UTF-8` |

Vẫn không tải được, nên phase tiếp tục. Thử thêm bằng chính CLI mới (`ingest words - --dry-run` với `candid`, User-Agent `os-widget-ingest`): `no audio candid audio HTTP 404 text/html`, khớp với Phát hiện 1 của nghiệm thu M4 (404 khi đổi User-Agent).

Trạng thái trước khi dọn: 62 dòng; 54 dòng có `audio_url` của dictionaryapi.dev; 8 dòng còn lại có khoá `audio_url` mang giá trị JSON `null` (`ostentatious`, `lucid`, `marrying`, `benevolent`, `tiresome`, `chaise`, `impatiently`, `fortune`). Câu update của phase không chạm 8 dòng này.

## Kiểm khi nạp

Branch `ingest-check-audio-url`. Sau khi tra từ, `ingest words` và `ingest book` tải hai byte đầu của `audio_url` (`Range: bytes=0-1`), cùng nhịp 300 ms và cùng chính sách thử lại (429 và 5xx thử lại sau 1, 2, 4 giây) như khi tra từ. Chỉ giữ URL khi mã là 200 hoặc 206 và `Content-Type` bắt đầu bằng `audio/`. Nếu không, từ vẫn được lưu nhưng không có `audio_url`, và dòng tiến độ in `no audio <từ> <lý do>` (ví dụ `no audio serendipity audio HTTP 403 text/html; charset=UTF-8`). Số "stored N, skipped M" không đổi, nên `scripts/acceptance-vocab.sh … 2` vẫn mong `stored 3, skipped 1`. Cờ `--keep-audio-unchecked` bỏ qua bước kiểm.

## Dọn live (22:34–22:35)

- Sao lưu: `\copy` toàn bộ `vocab_words` (`word, entry, origin, added_at, sent_at`) ra `~/Backups/os-widget/vocab_words-20261127-223451.csv` (CSV có header, mode 600, thư mục mode 700). File có 62 dòng dữ liệu, 54 dòng chứa URL dictionaryapi.dev.
- Update trong một transaction:
  `update public.vocab_words set entry = entry - 'audio_url' where entry->>'audio_url' like 'https://api.dictionaryapi.dev/%'`
  (đặt trong `with u as (… returning 1) select count(*)` để lấy số dòng). Trước khi `commit`, cùng transaction kiểm: số dòng đổi bằng số dòng đếm trước, còn 0 URL dictionaryapi.dev, vẫn 62 dòng, `added_at` và `sent_at` của mọi từ giống ảnh chụp đầu transaction. Cả bốn đúng thì mới `commit`.
- Số dòng: trước 62 tổng / 54 cần đổi; đổi 54; sau 62 tổng / 0 URL dictionaryapi.dev / 8 dòng còn khoá `audio_url` (`null`) / 23 dòng đã gửi (`sent_at` có giá trị), như trước.
- Lần chạy đầu dùng khối `DO $$ … $$` để kiểm; psql không thay biến bên trong `$$` nên câu đó lỗi cú pháp, psql dừng và transaction không được commit. Đã đọc lại: vẫn 62/54. Lần chạy thứ hai (ở trên) kiểm bằng `\if` và commit.
- Không có trigger trên `vocab_words`.

Khôi phục nếu cần: nạp file CSV vào bảng tạm rồi `update vocab_words v set entry = b.entry from backup b where v.word = b.word`.

## Còn lại cho phase 6

Yêu cầu 4 (thẻ cron kế tiếp không có `audio_url`, bấm nút cho `pronounce.play source=speech` và không có `pronounce.fallback`) cần app chạy và thẻ cron thật; để phase 6 kiểm khi cài lại trên MacBook.
