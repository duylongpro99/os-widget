# Review: định dạng file nhập bộ từ và loại mục (giai đoạn 1)

Kết quả: nhánh `pack-import-schema-and-item-kinds` đạt yêu cầu của giai đoạn 1 sau một sửa nhỏ về test, đã merge vào main (`dafb832`, `--no-ff`), giai đoạn 1 đã đánh dấu xong (`7ed5b02`), worktree và nhánh đã xoá. Bộ test đầy đủ trên main sau merge: cargo 237 passed, 0 failed; swift 502 tests passed.

## Phạm vi đã xem

- Diff nhánh so với main: `crates/envelope/src/vocab.rs`, `lib.rs`, `Cargo.toml`, `Cargo.lock`, `crates/cli/src/ingest/dictionary.rs`, `crates/envelope/tests/{vocab,pack_import}.rs`, 38 fixture cùng `README.md`, `docs/pack-import-format.md`, `docs/schemas/pack-import.schema.json`, `docs/architecture.md`.
- Đối chiếu với `plan.md`, `phase-01`, `phase-02` (SQL dùng lại fixture), quyết định của supervisor về Q1, Q2 và các lệch đã chấp nhận.

## Đối chiếu tiêu chí giai đoạn 1

- Tài liệu định dạng và schema khớp bảng quy tắc của phase: `format`, `pack`, hai mã ngôn ngữ, `origin` 1–200 ký tự, 1–2.000 mục, `text` một dòng tối đa 200 ký tự, `kind` bốn giá trị, `ipa`/`pos` bắt buộc chỉ với `word` (schema dùng `if/then`, `null` bị từ chối với `word`), `audio_url` https, khoá lạ bị từ chối ở mọi cấp. Quy tắc chéo trường (đếm nghĩa, đếm ví dụ) và quy tắc cần bộ từ được ghi là do server kiểm.
- Mỗi quy tắc có một fixture không hợp lệ; test bắt mọi lỗi schema phải trỏ đúng `_expect`.
- Body cũ giữ nguyên từng byte: `kind` mặc định `word` và không ghi ra khi là `word`; `ipa`/`pos` bỏ khi `None`; test `stored_entry_without_kind_serializes_byte_identically` so chuỗi.
- `check_vocab` chỉ đòi `ipa`/`pos` với `word`, lỗi nêu đúng trường (`ipa`, `body.pos`).
- Sửa biên dịch chỉ ở `crates/cli` (một file); `crates/worker` không cần sửa.
- `docs/architecture.md` nêu đúng quy tắc mới. Không tài liệu nào nói khác quyết định Q1 (SQL lưu `entry` của `word` không có khoá `kind`).
- `Cargo.lock`: chỉ thêm gói cho dev-dependency `jsonschema`; không gói nào của Worker đổi phiên bản.

## Phát hiện và sửa

1. Fixture dùng chung không giữ `check_vocab` khớp với định dạng file. Test fixture chỉ chạy các fixture không hợp lệ qua schema, nên nếu `check_vocab` lệch khỏi quy tắc `kind` (hay quy tắc mục khác mà nó cũng giữ) thì không fixture nào đỏ. Sửa ở `c0f0f2a` (trên nhánh, đã merge): thêm danh sách `ALSO_CHECKED_BY_ENVELOPE` gồm 12 fixture cấp mục, mỗi file phải bị `check_vocab` từ chối đúng trường `_expect`; README ghi thêm một câu. Các quy tắc chỉ thuộc file được ghi lý do trong comment: `kind` có thể vắng trong body (nghĩa là `word`), envelope không giới hạn độ dài `word`, không đòi synonym/example không rỗng, và bỏ qua khoá lạ.

Không có phát hiện nào cần quyết định của chủ dự án.

## Đột biến thử

Bỏ quy tắc "chỉ `word` mới bắt buộc `ipa`/`pos`" trong `check_vocab` (`None if false && body.kind.is_word()`): 5 test trong `tests/vocab.rs` đỏ (`word_without_ipa_names_the_field`, `word_without_pos_names_the_field`, `word_with_null_ipa_is_rejected`, `explicit_word_kind_still_requires_ipa`, `envelope_word_without_pos_names_the_body_field`). Sau sửa ở trên, `each_invalid_fixture_fails_on_its_expected_field` cũng đỏ (`word-with-null-pos`). Đã hoàn tác.

## Lưu ý cho giai đoạn sau (không phải lỗi của giai đoạn 1)

- Giai đoạn 2: `pack_word_body` (`supabase/migrations/20261203000000_language_packs.sql:482`) và `vocab_tick` cũ (`20261124000000_vocab.sql:249`) dựng `summary` bằng `'(' || (body ->> 'pos') || ') ' || …`. Với thành ngữ không có `pos`, cả chuỗi thành NULL. Brief giai đoạn 2 nên yêu cầu xử lý `pos` vắng (ví dụ dùng `kind`) và test pgTAP "idiom without ipa … pack_word_body returns it" phải kiểm `summary` không rỗng.
- Giai đoạn 2: phase file còn ghi `entry` gồm `kind` luôn có; theo Q1 phải bỏ `kind` khi là `word`.
- `check_vocab` vẫn chấp nhận synonym hoặc example rỗng (có từ trước), trong khi file nhập từ chối; nay đã ghi rõ trong test.

## Commit

- `c0f0f2a` test(envelope): run the item fixtures check_vocab shares through it
- `dafb832` merge: add the pack import format and vocab item kinds
- `7ed5b02` docs(plans): mark the input schema and item kinds phase completed
- (commit báo cáo này)

## Câu hỏi chưa giải quyết

Không có.
