# Báo cáo cook: định dạng file nhập bộ từ và loại mục

Kết quả: xong toàn bộ việc của giai đoạn "Input schema and item kinds" trên nhánh `pack-import-schema-and-item-kinds` (worktree `/Users/onedayin20902/personal/os-widget-worktrees/pack-import-schema-and-item-kinds`, tách từ main `4099de3`). `cargo test --workspace` qua heavy-run.sh: 237 passed, 0 failed (trước là 218; thêm 19 test). Chưa merge vào main.

## Commit

1. `1addf08` feat(envelope): add item kinds with ipa and pos required only for words
2. `f354651` feat(envelope): add the pack import JSON Schema with shared fixtures
3. `197c7c7` docs: describe the pack import file format and vocab item kinds
4. (commit báo cáo này)

## Thay đổi

- `crates/envelope/src/vocab.rs`: thêm `enum Kind { Word (mặc định), Phrase, Idiom, Collocation }` (dòng 46), trường `kind` với `#[serde(default, skip_serializing_if = "Kind::is_word")]` (dòng 18); `ipa`, `pos` thành `Option<String>` với `default` và `skip_serializing_if = "Option::is_none"` (dòng 21, 25). `check_vocab` (dòng ~101–110): khi có giá trị thì không được rỗng; khi thiếu hoặc `null` mà `kind` là `word` thì lỗi `"is required for a word"` đúng trường (`ipa`, `pos`, `body.pos`…).
- `crates/envelope/src/lib.rs`: export `Kind`.
- `crates/cli/src/ingest/dictionary.rs`: sửa biên dịch (`kind: Kind::Word`, `ipa: Some(..)`, `pos: Some(..)`) và các assert test. Hành vi `ingest` không đổi. `crates/worker` không cần sửa: test `words[3].ipa` vẫn qua vì lỗi giờ đến từ `check_vocab` với trường `ipa`.
- `crates/envelope/tests/vocab.rs`: thay test "missing ipa at the root" bằng `word_without_ipa_names_the_field`; thêm 14 test về loại mục, trong đó `stored_entry_without_kind_serializes_byte_identically` dùng một chuỗi có dạng `pack_words.entry` do `ingest` ghi (đủ khoá, `context: null`) và so `to_string` từng byte.
- `docs/schemas/pack-import.schema.json` (draft 2020-12), `docs/pack-import-format.md` (tiếng Việt: JSON, bảng quy tắc kèm cột "ai kiểm", bố cục Excel, ba ví dụ word/idiom/collocation cả JSON lẫn dòng Excel), đoạn quy tắc `vocab` trong `docs/architecture.md` mục 3.2.
- Fixture: `crates/envelope/tests/fixtures/pack-import/` gồm 6 file `valid/` (word, idiom, collocation, phrase-with-pos, long-text 200 ký tự, mixed) và 32 file `invalid/`, cùng `README.md` liệt kê từng file, `_expect`, quy tắc và lớp bắt lỗi.
- `crates/envelope/tests/pack_import.rs` + `jsonschema = 0.65` (dev-dependency, `default-features = false`, không có HTTP); `Cargo.lock` thêm khoảng 420 dòng chỉ cho dev.

## Cách test dùng fixture

- File hợp lệ: schema không báo lỗi nào, và mỗi mục (đổi `text` → `word`, `translation` → `translations.<target_lang>`) qua `parse_vocab`/`check_vocab`. Có thêm kiểm tra các file hợp lệ phủ đủ bốn `kind`.
- File không hợp lệ: bỏ `_expect`, rồi mỗi file thuộc đúng một lớp:
  - schema bắt (26 file): mọi lỗi của schema phải trỏ đúng `_expect`; lỗi `required` và `additionalProperties` được đổi thành đường dẫn của chính khoá thiếu hoặc khoá lạ;
  - `check_vocab` bắt (2 file đếm nghĩa/ví dụ): schema phải chấp nhận, `check_vocab` báo đúng `_expect`;
  - chỉ server bắt (4 file: pack không tồn tại, lệch `source_lang`, `target_lang` không thuộc pack, `text` trùng): schema và `check_vocab` đều phải chấp nhận, để file chỉ vi phạm một quy tắc.
- README phải liệt kê mọi fixture; danh sách hai lớp sau phải trỏ tới file có thật. Đã thử sửa sai một `_expect` thì test đỏ.

## Lệch so với phase file và lý do

- Test chạy với `-j 2` thay vì `-j 4` như brief: hook `test-run-guard` trên máy chặn mọi `cargo test` có `-j` lớn hơn 2.
- Fixture ngoài danh sách tối thiểu: thêm `long-text.json` (giai đoạn app cần mẫu 200 ký tự) và `mixed.json` (ví dụ ba loại trong tài liệu); invalid có thêm vài quy tắc tách đôi (dạng mã ngôn ngữ, `origin` quá dài, `kind` thiếu, `word` có `pos: null`).
- Một `word` ghi `"kind": "word"` tường minh sẽ được ghi lại không có khoá `kind` (cần để body cũ giữ nguyên từng byte). Nếu SQL lưu `entry` có `kind: "word"`, body gửi đi qua Rust sẽ thiếu khoá đó, nhưng nghĩa không đổi.
- `context` chuỗi rỗng được chấp nhận (khớp với ghi chú của giai đoạn SQL "bỏ khoá tuỳ chọn rỗng"); `ipa`/`pos` rỗng thì bị từ chối ở mọi loại.
- Schema không có `$id` vì chưa có URL công khai; `$schema` trong file nhập là chuỗi tuỳ ý.

## Câu hỏi cho review

1. SQL `pack_import` nên lưu `entry` của `word` không có khoá `kind`, để khớp với cách Rust ghi và để lần nhập lại so sánh bằng nhau?
2. `items-too-many.json` nặng 256 KB (2.001 mục, mỗi mục một dòng). Giữ như vậy hay để test SQL tự sinh?
