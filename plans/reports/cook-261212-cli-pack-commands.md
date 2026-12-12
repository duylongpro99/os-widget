# Cook: lệnh `pack` của CLI, đọc và viết Excel, gỡ `os-widget ingest`

Ngày 2026-12-12. Session `pack-import-p04-cook`. Branch `cli-pack-commands`, worktree `/Users/onedayin20902/personal/os-widget-worktrees/cli-pack-commands`, tách từ main `3f1a868`. Chưa merge, chưa push.

## Kết quả

`os-widget pack list|status|create|targets|publish|unpublish|template|import` đã chạy được với Worker và Supabase local. File `.xlsx` được đổi sang JSON của định dạng nhập; lỗi bố cục sheet được CLI báo trước khi gửi, còn lỗi của SQL được đổi từ đường dẫn JSON về ô, dạng `items!R6 (definition_translated)`. `os-widget ingest` đã gỡ hẳn; clap từ chối nó là `InvalidSubcommand` và `--help` không còn nhắc tới.

## Commit

| SHA | Nội dung |
|---|---|
| `3a20c50` | feat(cli): lệnh `pack`, client, đọc/viết Excel, `FakeServer` chuyển sang test của pack, `main.rs` bỏ `Ingest` |
| `c4ac031` | refactor(cli): xoá `crates/cli/src/ingest/` (4 file) và fixture `book/`, `dictionary/` |
| `a6dc178` | chore(scripts): bỏ tiêu chí 2, 3 và helper `ingest` của `scripts/acceptance-vocab.sh` |
| `b0f4e18` | docs: dạng ô lỗi trong `docs/pack-import-format.md`; doc comment `crates/envelope/tests/vocab.rs:387` |
| `1bc0e9a` | fix(cli): ô trống trong các dòng mục cũng được ghi với định dạng Text |

## Thay đổi

- Mới: `crates/cli/src/pack/{mod.rs, client.rs, xlsx.rs, fake_server.rs, tests.rs, xlsx/tests.rs}`, `crates/cli/tests/fixtures/pack-import/*.xlsx` (6 workbook, sinh từ JSON fixture bằng test `write_xlsx_fixtures` đánh `#[ignore]`; test `committed_workbooks_match_the_json_fixtures` bắt lệch).
- Sửa: `crates/cli/src/main.rs`, `crates/cli/Cargo.toml`, `Cargo.lock`, `scripts/acceptance-vocab.sh`, `crates/envelope/tests/vocab.rs`, `docs/pack-import-format.md`.
- Xoá: `crates/cli/src/ingest/{mod,dictionary,book,stopwords}.rs`, `crates/cli/tests/fixtures/book/`, `crates/cli/tests/fixtures/dictionary/`.
- Phụ thuộc mới: `calamine 0.40.0` (đọc), `rust_xlsxwriter 0.105.0` (viết), đều không bật feature nào.

## Vị trí chính

- Bản đồ dòng của Excel: `CellMap` `crates/cli/src/pack/xlsx.rs:60`, ghi dòng ở `:369` (mục mới) và `:394` (mỗi nghĩa).
- Kiểm bố cục: thiếu sheet `:173`, tiêu đề sai `:315` (`header_ok` `:414`), ô cấp mục trên dòng nối tiếp `:375`, ô số/ngày/bool `text` `:217` và `not_text` `:228`, ô ngoài 13 cột `:342`, khoá lạ/trùng của sheet `pack` trong `read_pack`.
- Đổi đường dẫn SQL về ô: `CellMap::locate` `xlsx.rs:79`, `item_cell` `:104`; dùng ở `Prepared::locate` `mod.rs:531` và `import_report` `mod.rs:628`.
- Lệnh gọi import luôn có `dry_run`: `client.rs:79`; gọi từ `mod.rs:621`.
- Test từ chối `ingest` (cùng kiểm `--help`): `crates/cli/src/main.rs:633`.

## Kiểm thử

- `cargo test --workspace -j 2 -- --test-threads=2` qua heavy-run: 187 qua, 0 hỏng, 1 bỏ qua (`write_xlsx_fixtures`). So với 243: bỏ 83 test của module ingest và 7 test tham số `ingest` trong `main.rs`, thêm 33 test của `pack` và 1 test từ chối `ingest` (CLI từ 114 thành 58). Sau commit sửa cuối, `cargo test -p cli` chạy lại 58/58; `cargo clippy -p cli --all-targets` không cảnh báo.
- Test chính: mọi fixture `valid` qua JSON → xlsx → JSON bằng bản gốc (so sau khi bỏ `$schema`, `null` và danh sách rỗng, những thứ định dạng coi là như không có); 18 fixture `invalid` mà sheet biểu diễn được có `_expect` chỉ đúng ô; lỗi bố cục (thiếu sheet, tiêu đề sai, ô cấp mục trên dòng nối tiếp, ô số, ô bool, ô ngoài cột, khoá `pack` lạ/trùng, file không phải xlsx); mỗi route với stub, và 401/403/404/413/422/502.
- `bash -n scripts/acceptance-vocab.sh` qua; chạy không tiêu chí thì chọn 4 và 5 (dừng ở kiểm `CLIENT_TOKEN` của tiêu chí 4), `2` bị từ chối.
- `git grep -nE 'ingest|vocab/words' -- crates/cli scripts`: chỉ còn test `the_retired_ingest_command_is_unknown_and_not_in_help` (3 dòng).

## Chạy tay ở local

Supabase local (heavy-run `supabase start` rồi `supabase db reset`), `npx wrangler@4.166.0 dev --port 8796 --local` với `.dev.vars` trong worktree (URL local, khoá service role local, hai token bịa từ `openssl rand`). CLI gọi với `OS_WIDGET_SERVER=http://localhost:8796` và token bịa đặt ngay trên lệnh. Workbook được điền bằng openpyxl.

| Bước | Lệnh | Kết quả |
|---|---|---|
| 1 | `pack create import-test --name "Import test" --source en --target vi --source-note "Owner list\|\|"` | exit 0, draft, `en → vi`, sources `Owner list` |
| 2 | `pack status import-test` | items 0, `vi: done 0, pending 0, failed 0` |
| 3 | `pack template x.xlsx --pack import-test` | exit 0; mọi ô của hai sheet là `@` (Text) |
| 4 | điền: thêm `give up` (phrase, pos verb) cạnh word, idiom, collocation của template | |
| 5 | `pack import filled.xlsx --dry-run` | `would add 4, update 0, leave 0 unchanged, reset 0` |
| 6 | `pack import filled.xlsx` | `added 4, updated 0, unchanged 0, … reset 0` |
| 7 | nhập lại | `added 0, updated 0, unchanged 4` |
| 8 | sửa gloss của `break the ice` | `added 0, updated 1, unchanged 3` |
| 9 | file hỏng bố cục, `--dry-run` | exit 2: `items!R3 (kind): must be empty on a row without text…`, `items!R6 (pos): is a number, not text: format the column as Text…`; không gửi gì |
| 10 | file sai giá trị, `--dry-run` | exit 2: `items!R4 (gloss): is required`, `items!R5 (examples_translated): must have 2 examples, like its source meaning`, `items!R6 (kind): must be word, phrase, idiom or collocation` |
| 11 | `pack targets import-test vi,ja` | `en → vi, ja` |
| 12 | `pack import ja.json` (`target_lang: "ja"`, 2 mục) dry run rồi thật | `updated 2, … reset 1`; status: `ja: done 2`, `vi: done 3, pending 1` |
| 13 | JSON gloss rỗng / slug lạ | exit 2 `items[0].translation.gloss: must not be blank` / `pack: no pack has the slug no-such-pack …` |
| 14 | publish, unpublish; client token; token sai | 200, 200; `HTTP 403 … is not a publish token` exit 1; `HTTP 401 … (check OS_WIDGET_PUBLISH_TOKEN)` exit 1 |

Bước 12: file `ja` của tôi bỏ `context` của `break the ice`, nên phần nguồn đổi và bản dịch `vi` của mục đó về `pending`. Đây là đúng thiết kế (trigger sẵn có), nhưng nghĩa là file ngôn ngữ đích thứ hai phải lặp lại y nguyên phần nguồn; phase 6 nên dùng đúng phần nguồn khi thử `ja`.

## Dọn dẹp

`wrangler dev` (port 8796) đã dừng; `pgrep -fl "wrangler|workerd"` trống, port trống. `.dev.vars` và `.wrangler/` đã xoá; hai file token tạm trong scratchpad đã xoá. `crates/worker/build/` (kết quả build, bị git ignore) còn lại vì hook của repo chặn xoá đường dẫn `build`. `supabase stop` đã chạy; `docker ps` không còn container supabase. Pack `import-test` chỉ có trong DB local.

## Lệch so với brief

- Doc định dạng ghi ô lỗi dạng `items!6:definition_translated`; tôi theo brief (`items!R<n> (<cột>)`) và sửa một gạch đầu dòng trong `docs/pack-import-format.md` cho khớp, thêm dạng `pack!R3 (source_lang)` cho phần đầu file.
- CLI tự kiểm dạng slug của trường `pack` trước khi gửi (cần để dựng URL); mọi quy tắc khác vẫn là của SQL.
- `worker-build` do `wrangler dev` gọi tự chạy cargo không có `-j 2`; tôi không điều khiển được lệnh đó.

## Câu hỏi còn mở

Không có.
