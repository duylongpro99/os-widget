# Cook: route pack của Worker và gỡ `POST /vocab/words`

Ngày 2026-12-12. Session `pack-import-p03-cook`. Branch `pack-import-worker-routes`, worktree `/Users/onedayin20902/personal/os-widget-worktrees/pack-import-worker-routes`, tách từ main `77e285e`. Không merge, không deploy, không chạm hệ thống live.

## Kết quả

Worker có năm route pack, chỉ cho publish token: `GET /packs`, `POST /packs`, `GET /packs/{slug}`, `PATCH /packs/{slug}` và `POST /packs/{slug}/import?dry_run=true|false`. File import được chuyển nguyên vẹn sang `pack_import`: Worker không parse, và ở bản cuối thậm chí không chép byte của file vào Wasm. `POST /vocab/words` đã gỡ và trả 404; `vocab::tick` giữ nguyên. Mọi ca chạy local trả đúng mã trạng thái.

## Commit

| SHA | Commit |
|---|---|
| `6bc28f9` | docs(envelope): stop naming the vocab words endpoint and ingest in vocab docs |
| `41553fa` | refactor(worker): add an RPC call that returns the PostgREST answer whole |
| `f982213` | feat(worker): add pack management and import routes |
| `da8d162` | feat(worker)!: remove POST /vocab/words |
| `7f55d63` | perf(worker): forward the import file as bytes without copying it into Wasm |

Commit cuối cùng của branch là commit báo cáo này.

File đã đổi: `crates/worker/src/packs.rs` (mới), `crates/worker/src/lib.rs`, `crates/worker/src/supabase.rs`, `crates/worker/src/vocab.rs`, `crates/envelope/src/vocab.rs` và `crates/envelope/tests/vocab.rs` (chỉ doc comment). Không cần đổi `Cargo.lock`.

## Vị trí trong mã

- Các nhánh route: `crates/worker/src/lib.rs:62-66` (gọi handler), `:113-117` (`/packs`), `:138-153` (`pack_route` cho `/packs/{slug}` và `/packs/{slug}/import`, slug sai thì 404). Quyền publish nằm ở `Route::role`.
- Ghép body import: `crates/worker/src/packs.rs:125-128` (Blob gồm phần đầu, ArrayBuffer của file, phần đuôi) và `import_args_around` ở `:173`. Thứ tự là `{"p_file":<file>,"p_slug":"…","p_dry_run":…}`.
- Kiểm 413: `crates/worker/src/packs.rs:117` (theo `Content-Length`, trước khi đọc body) và `:121` (theo số byte thật, cho body chunked không có `Content-Length`).
- Slug không tồn tại:
  - Import: `import_outcome` ở `crates/worker/src/packs.rs:188-207` trả 404 `{"error":"pack not found"}` chỉ khi `errors` có đúng một phần tử, `path` là `pack`, `message` bắt đầu bằng `no pack has the slug ` và không có khoá `more`; các trường hợp khác là 422 với nguyên body SQL. Câu SQL được so khớp: `supabase/migrations/20261213000000_pack_import.sql:429` (`format('no pack has the slug %s', p_slug)`).
  - `GET /packs/{slug}`: `pack_info` trả SQL null cho slug lạ (migration `:14-34`), PostgREST gửi `null`, Worker trả 404 (`packs.rs:83`).
  - `PATCH /packs/{slug}`: `pack_update` raise `P0002` (migration `:122-123`), Worker trả 404 (`packs.rs:214`).
- Các lỗi khác của nhóm quản lý: `23505` (`pack exists`, migration `:65`) thành 409; `22023` và `23514` thành 400 `{"error":"invalid pack","message":…}`; mã khác thành 502. Ở import, `PGRST102`, `22P02` và `22P05` thành 400 `{"error":"invalid json"}`.

## Kiểm thử

- `cargo test --workspace -j 2 -- --test-threads=2`: 242 passed, 0 failed (main là 238: bỏ 8 test của phần POST trong `vocab.rs`, thêm 9 test trong `packs.rs`, 2 trong `lib.rs`, 1 trong `supabase.rs`).
- `supabase test db`: 197/197 PASS sau `supabase db reset`. Lần chạy đầu ngay sau vòng thử local báo 1 lỗi ở `language_packs.test.sql` test 1, vì pack `import-test` tôi tạo lúc thử còn trong DB; reset rồi chạy lại thì xanh. Không phải test flaky.
- `cargo build -p os-widget-worker` không có cảnh báo; `cargo clippy` (host và `wasm32-unknown-unknown`) sạch.
- `git grep -n 'vocab/words\|vocab_upsert' -- crates/worker crates/envelope` chỉ còn hai dòng trong test `the_removed_vocab_words_endpoint_is_404` (`lib.rs:235`, `:237`).

## Chạy local

Supabase local (session này khởi động qua heavy-run, rồi `supabase db reset`), `npx wrangler@4.166.0 dev --port 8795 --test-scheduled` ở chế độ local với `.dev.vars` trong worktree (URL local, khoá service role local, hai token bịa). Pack thử `import-test` (en → vi) tạo qua `POST /packs`.

| Ca | Kết quả |
|---|---|
| `GET /packs` | 200 |
| `POST /packs` mới / trùng slug / slug sai / thiếu `name` | 201 / 409 / 400 / 400 |
| `GET /packs/import-test` / slug lạ | 200 / 404 |
| `PATCH` đổi tên / khoá lạ / slug lạ / status sai | 200 / 400 / 404 / 400 |
| Import file hợp lệ (fixture `mixed.json`, 3 mục), dry run | 200, `added 3`, không ghi gì (counts vẫn 0) |
| Import thật / import lại | 200 `added 3` / 200 `unchanged 3` |
| Sửa một bản dịch rồi import | 200 `updated 1, unchanged 2` |
| File sai (fixture `word-without-ipa`) | 422 `{"errors":[{"path":"items[0].ipa","message":"is required"}]}` |
| Slug lạ (fixture `pack-unknown`) | 404 `{"error":"pack not found"}` |
| Slug lạ kèm mục sai | 422 với cả hai lỗi |
| Body 5 MB + 10 byte, có `Content-Length` / chunked | 413 / 413 |
| Body không phải JSON / UTF-8 hỏng / rỗng | 400 / 400 / 400 |
| Thiếu `dry_run` | 400 `invalid dry_run` |
| Body chèn thêm `"p_dry_run": false, "p_slug": "english"` với `dry_run=true` | 200, `dry_run: true`, chạy trên `import-test`: khoá của Worker đứng sau nên thắng |
| Client token / không token | 403 / 401 |
| `POST /vocab/words` với publish token | 404 |
| `GET /items` với client token | 200 |
| `curl "http://127.0.0.1:8795/__scheduled?cron=*/5+*+*+*+*"` | log đúng một dòng `vocab.tick status=empty` (pack `english` local rỗng) |
| Import thật 2.000 mục (1,47 MB) / import lại | 200 `added 2000` (0,58 s) / 200 `unchanged 2000` (0,78 s) |

## CPU của import 2.000 mục

Cách đo: thời gian CPU của tiến trình `workerd` chạy Worker (đọc bằng `ps -o time=` trước và sau 20 request dry run liên tiếp, chia cho 20), qua heavy-run. Đây là cận trên: nó gồm cả phần việc của runtime như nhận 1,47 MB từ curl và gửi 1,47 MB sang PostgREST, mà Cloudflare không tính hết vào CPU của isolate. Mốc so sánh là `GET /packs` đo cùng cách.

| Bản | `GET /packs` | Import 2.000 mục, dry run |
|---|---|---|
| Đọc body bằng `text()` rồi ghép chuỗi trong Wasm (`f982213`) | 3–6 ms/request | 16 ms/request |
| Body là ArrayBuffer, gửi trong Blob, không vào Wasm (`7f55d63`) | 3 ms/request | 9–10 ms/request |

Tôi cũng thử CPU profile qua inspector của `wrangler dev` (`Profiler.start/stop`): mỗi request chỉ có 14–21 mẫu không idle (khoảng 1,4–2,1 ms ở chu kỳ 100 µs), nhưng workerd lấy mẫu không đều nên con số này không đáng tin và tôi không dùng nó làm kết quả. Local không khẳng định được hạn mức 10 ms trên Cloudflare; phase 6 nên đọc `cpuTime` trong `wrangler tail` khi import thật trên live (cách đo của M0).

## Dọn dẹp

`wrangler dev` của session này đã dừng (`pgrep -fl "wrangler|workerd"` trống, port 8795 trống). `.dev.vars` và `.wrangler/` trong worktree đã xoá; `crates/worker/build/` (kết quả build, bị git ignore) còn lại vì hook của repo chặn lệnh xoá đường dẫn đó. Supabase local do session này khởi động đã dừng bằng `supabase stop`; `docker ps` không còn container supabase.

## Lệch so với phase

1. Thứ tự body import là `{"p_file":…,"p_slug":…,"p_dry_run":…}` thay vì để `p_file` cuối như phase ghi. Lý do: body chỉ được ghép chuỗi, nên một body cố ý sai có thể chèn thêm khoá; với file đứng đầu, khoá của Worker đứng sau và thắng (Postgres `json_to_record` lấy giá trị cuối), đã kiểm local ở ca "body chèn thêm".
2. Body chèn một khoá lạ (ví dụ `{}, "x": 1`) làm PostgREST không tìm thấy hàm (`PGRST202`), Worker trả 502 chứ không phải 400. Tôi không đổi thành 400 vì cùng mã đó cũng xuất hiện khi migration chưa được push, và khi ấy 400 sẽ che lỗi vận hành. Chỉ publish token gọi được route này.
3. `dry_run` là bắt buộc và phải đúng một giá trị `true` hoặc `false`; thiếu hoặc sai thì 400 `invalid dry_run`, để một lệnh gõ thiếu không vô tình ghi thật. Phase 4 (CLI) cần gửi tham số này.
4. Bản tối ưu Blob (`7f55d63`) không có trong phase; tôi thêm vì bản ghép chuỗi đo được 16 ms theo cách đo trên.
5. `crates/envelope/tests/vocab.rs:387` vẫn ghi "as the ingest command stores it"; dòng này mô tả dữ liệu cũ, không nhắc `POST /vocab/words`, nên để phase 4 hoặc 6 sửa cùng lúc gỡ `ingest`.

## Câu hỏi còn mở

- Supervisor có chấp nhận ba lệch 1–3 ở trên không (thứ tự body, 502 cho `PGRST202`, `dry_run` bắt buộc)?
