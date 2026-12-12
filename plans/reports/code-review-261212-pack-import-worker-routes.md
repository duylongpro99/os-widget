# Review: route pack của Worker và gỡ `POST /vocab/words`

Ngày 2026-12-12. Session `pack-import-p03-review`. Branch `pack-import-worker-routes` (phase 3 của plan `261202-1505-enrichment-pipeline`), tách từ main `77e285e`.

## Kết quả

Branch đúng spec và an toàn; không có lỗi chặn merge. Tôi thêm hai commit nhỏ (một doc comment, một test), merge vào main bằng `--no-ff` ở `d036437`, đánh dấu phase 3 xong ở `47cf50d`, rồi xoá worktree và branch. Không deploy, không chạm hệ thống live, không chạy `wrangler dev` (không có sửa nào đổi cách xử lý request).

## Đã kiểm

- **Quyền.** Năm route pack đều là `Role::Publish` (`crates/worker/src/lib.rs` `Route::role`). Token được kiểm trước khi định tuyến: không token hoặc token sai trả 401, client token trả 403. Test `only_publishing_and_packs_need_the_publish_token` giữ điều này.
- **Slug.** `pack_route` kiểm `is_slug` (cùng luật với check của `language_packs.slug`) trước khi tạo route, nên slug sai trả 404 mà không gọi SQL. Đường dẫn còn percent-encoded nên `%` bị loại.
- **413.** Kiểm `Content-Length` trước khi đọc body, rồi kiểm số byte thật sau khi đọc, cả hai trước RPC.
- **Không parse file.** File đi dạng ArrayBuffer trong Blob `{"p_file":` + file + `,"p_slug":…,"p_dry_run":…}`; Rust chỉ parse kết quả nhỏ của SQL. `Content-Type: application/json` đặt tường minh nên kiểu rỗng của Blob không ảnh hưởng.
- **Map lỗi.** `PGRST102`/`22P02`/`22P05` thành 400 `invalid json`; kết quả có `errors` thành 422 với body SQL; slug lạ: GET 404 (SQL null), PATCH 404 (`P0002`), import 404 chỉ khi lỗi duy nhất ở `pack` với câu của migration `:429`; `23505` thành 409; `22023`/`23514` thành 400 kèm `message`; còn lại 502. Các câu được trả ra là câu SQL cố ý raise hoặc tên check constraint, không có khoá hay URL. `upstream_failure` chỉ log status và code, không log body (body có thể trích file).
- **Gỡ `POST /vocab/words`.** Route, variant, role, handler và phần POST của `vocab.rs` cùng test đã gỡ; `vocab::tick` và hai test của nó còn nguyên. `git grep` trong `crates/worker` và `crates/envelope` chỉ còn test 404. Doc module của `lib.rs` và `vocab.rs` đã cập nhật.
- **Các quyết định của supervisor** (thứ tự body, `PGRST202` thành 502, `dry_run` bắt buộc, Blob) đều đã cài đúng; tôi không đổi.

## Phát hiện và sửa

| Commit | Nội dung |
|---|---|
| `403dde3` | docs(worker): doc của `Role::Publish` vẫn ghi "May only publish items"; sửa thành publish item và quản lý, import pack. Hành vi đã có test vai trò giữ. |
| `eccdcf7` | test(worker): thêm ca khoá chèn viết bằng escape (`"p_slug"`) vào test thứ tự khoá, và test mới `a_file_cannot_swallow_the_given_slug_and_mode`: file để mở chuỗi, object, mảng, hoặc kết thúc bằng `\` thì toàn bộ body không còn là JSON, PostgREST từ chối (400) trước khi gọi hàm. |

Khoá chèn: test trên chuỗi ghép bằng chính `import_args_around` (cùng phần đầu, phần đuôi mà Blob dùng) cho thấy `p_slug`/`p_dry_run` của Worker luôn đứng cuối, nên thắng; bằng chứng local của cook: body chèn `"p_dry_run": false, "p_slug": "english"` với `dry_run=true` vẫn chạy dry run trên `import-test`.

Ghi chú không sửa (mức thấp): body chunked không có `Content-Length` được đọc hết vào bộ nhớ trước khi kiểm 5 MB. Chỉ người có publish token làm được, và Cloudflare tự giới hạn cỡ request, nên tôi không đổi.

## Mutation

Cho `Route::ImportPack` sang `Role::Client` (client token tới được import): `cargo test -p os-widget-worker` báo `only_publishing_and_packs_need_the_publish_token` FAILED (49 qua, 1 hỏng). Đã revert, cây sạch.

## Kiểm thử trên main đã merge

- Qua heavy-run: `cargo test --workspace -j 2 -- --test-threads=2` 243 qua, 0 hỏng (242 của cook cộng 1 test mới); `swift test` 519/519 qua. Không có test flaky.
- `cargo build -p os-widget-worker -j 2` sau khi `touch` lại `lib.rs`: 0 cảnh báo, không có dead code.

## CPU

Cận trên 9–10 ms/request ở local là phần lớn việc của runtime (nhận và gửi 1,47 MB), không phải mã Rust: Worker chỉ kiểm token, đọc query, ghép Blob và parse kết quả đếm nhỏ. Không còn cách rẻ nào trong Rust. Cách duy nhất còn lại là stream body thẳng sang PostgREST (ghép ReadableStream thay vì đọc ArrayBuffer), nhưng như vậy phải đếm byte bằng callback JS cho mỗi chunk để giữ 413 với body chunked, và cần kiểm PostgREST nhận upload chunked; chỉ nên làm nếu `cpuTime` live vượt 10 ms. Phase live acceptance đọc `cpuTime` trong `wrangler tail`.

## Dọn dẹp

Worktree đã xoá bằng `git worktree remove` không cần `--force` (chỉ còn file bị ignore); branch đã xoá. Session này không khởi động tiến trình nền nào ngoài lần chạy test qua heavy-run, đã kết thúc.

## Việc còn lại cho phase sau

- `crates/cli/src/ingest/mod.rs` và `crates/cli/src/main.rs` vẫn gọi `POST /vocab/words`; sau khi Worker này được deploy, lệnh `ingest` sẽ nhận 404. Phase 4 cần gỡ hoặc thay nó trước phase 6.
- `crates/envelope/tests/vocab.rs:387` vẫn nhắc ingest.
- `docs/architecture.md` §4.1 vẫn liệt kê `POST /vocab/words` và câu "token publish chỉ gọi được `POST /items` và `POST /vocab/words`"; phase 6 viết lại.

## Câu hỏi còn mở

Không có.
