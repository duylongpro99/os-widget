# Báo cáo: migration SQL nhập bộ từ (pack import)

Nhánh `pack-import-sql`, worktree `/Users/onedayin20902/personal/os-widget-worktrees/pack-import-sql`, tách từ `main` b0d1ee5. Chưa gộp vào `main`.

## Kết quả

- Migration `supabase/migrations/20261213000000_pack_import.sql` thêm `pack_list`, `pack_create`, `pack_update`, `pack_info`, `pack_import` và các hàm phụ kiểm tra; định nghĩa lại `vocab_tick` (chỉ đổi dòng summary); cuối file xoá `vocab_upsert`.
- Script gỡ `supabase/rollback/20261213000000_pack_import.down.sql` xoá các hàm mới, dựng lại `vocab_upsert` và `vocab_tick` đúng như `20261203000000_language_packs.sql` (chép nguyên văn từ file đó), cùng các dòng revoke/grant, và xoá phiên bản khỏi `schema_migrations`.
- `supabase test db`: 196/196 test qua, 4 file (`language_packs` 49, `pack_import` 55, `pack_import_fixtures` 39, `vocab_tick` 53).
- Apply → down → apply trên máy: sau khi gỡ, `vocab_upsert` có lại, `service_role` gọi được, `anon` không; `vocab_tick` về bản cũ; phiên bản bị xoá khỏi lịch sử. `supabase migration up --local` áp lại sạch, `pack_import` có lại.
- Dry run 2.000 mục (796 kB, mỗi mục hai nghĩa): khoảng 0,34 s; nhập thật 0,40 s; nhập lại (2.000 `unchanged`) khoảng 0,6 s. File 2.000 mục đều sai (8.000 lỗi): 1,5 s, trả 200 lỗi và `"more": 7800`. Xa ngưỡng 5 s của phase.

## Vị trí trong migration

- `pack_import`: `20261213000000_pack_import.sql:386`.
- Quy tắc bỏ `kind` khi là `word` trong hàm dựng entry: `:364` (hàm `pack_import_entry` ở `:353`).
- `vocab_tick` lấy nhãn từ `kind` khi thiếu `pos`: `:774`.
- `drop function public.vocab_upsert(text, jsonb)`: `:838`.

## Quyết định của supervisor đã áp dụng

1. Entry bỏ `kind` khi là `word`, bỏ `ipa`, `pos`, `audio_url`, `context` khi null hoặc trống. `synonyms`, `antonyms` luôn có (mặc định `[]`) và `examples` của mỗi nghĩa luôn có, đúng như bảng ở phase 2 và như các body đã lưu. Test: một body lưu từ trước khi có `kind` được nhập lại thì báo `unchanged`.
2. `vocab_tick` dùng `coalesce(body->>'pos', body->>'kind')`. Test pgTAP: thành ngữ không `ipa`/`pos` được gửi với summary `(idiom) meaning of …`; cụm từ có `pos` vẫn dùng `pos`. Đã xem `pack_word_body` và phần còn lại của `vocab_tick`: không chỗ nào khác đọc `ipa`/`pos`.
3. `invalid/items-too-many.json` giữ nguyên; case pgTAP nhúng đúng nội dung file đó.
4. Fixture đến pgTAP bằng generator: `scripts/pack-import-pgtap.sh` (bash + jq) đọc mọi file trong `crates/envelope/tests/fixtures/pack-import/{valid,invalid}`, bỏ khoá `_expect`, và ghi `supabase/tests/pack_import_fixtures.test.sql`. Fixture hợp lệ phải được thêm hết dưới dạng `added`; fixture sai phải bị từ chối với tập đường dẫn lỗi đúng bằng `{_expect}` (không thêm lỗi nào khác). `--check` báo file đã cũ. Theo quyết định của supervisor, thêm `crates/envelope/tests/pgtap_fixtures.rs`: `cargo test` thất bại khi một fixture chưa có case (hoặc case của fixture đã xoá còn sót). Test này chỉ so tên; sửa nội dung một fixture mà không chạy lại generator thì chỉ `--check` bắt được.

## Hành vi của `pack_import`

- Kiểm tra toàn bộ file và gom mọi lỗi `[{path, message}]`, tối đa 200, thêm `"more": n` khi còn. Có lỗi thì không ghi gì.
- `pack` của file phải trùng `p_slug`; slug không tồn tại báo lỗi ở `pack` (không raise), nên Worker và CLI xử lý một kiểu kết quả.
- Phân loại theo `lower(btrim(text))`; `entry.word` là `btrim(text)`. `updated` khi entry khác, mục đang chờ (`enrich_status` khác `done`), hoặc bản dịch của `target_lang` thiếu, chưa `done`, khác `gloss`/`meanings`, hay có `provider` (bản dịch máy được thay bằng bản trong file).
- Chỉ ghi các mục `added`/`updated`: `pack_words` trước (trigger đưa bản dịch về `pending`), rồi upsert bản dịch `target_lang` với `provider = null`, `reviewed_fields = '{}'`. Mục `unchanged` không bị đụng tới, giữ cả `origin` cũ.
- `other_langs_reset` đếm các dòng bản dịch ngôn ngữ khác của mục có entry đổi mà trước đó chưa ở `pending`.
- Khoá `pg_advisory_xact_lock(hashtext('os-widget.pack_import:' || p_slug))` khi nhập thật (thêm tiền tố để không trùng khoá của `vocab_tick`).

## Chuyển test khỏi `vocab_upsert`

- `language_packs.test.sql`: các ca trigger dùng `insert … on conflict (pack_id, word) do update set entry = excluded.entry`; bỏ hai assertion chỉ mô tả hàm cũ; `plan(51)` thành `plan(49)`.
- `vocab_tick.test.sql`: `add_words` chèn thẳng vào `pack_words` của pack English với `done`; bỏ phần `vocab_upsert` nhưng giữ ca ràng buộc chữ thường; bỏ các kiểm quyền của `vocab_upsert`; `plan(69)` thành `plan(53)`.
- `git grep vocab_upsert -- supabase/tests` chỉ còn assertion "hàm đã mất" trong `pack_import.test.sql`.

## Kiểm tra khác

- `cargo test --workspace -j 2 -- --test-threads=2`: 238 test qua (237 cũ + test mới `pgtap_fixtures`).
- Supabase cục bộ chưa chạy lúc bắt đầu; đã khởi động (chỉ container cơ sở dữ liệu) và đã `supabase stop` khi xong.

## Lệch so với phase

- Thêm `crates/envelope/tests/pgtap_fixtures.rs` (supervisor cho phép).
- Các ca fixture nằm trong file riêng `pack_import_fixtures.test.sql` do generator ghi, không nằm trong `pack_import.test.sql`.
- Khoá advisory có tiền tố, như trên.

## Câu hỏi còn mở

Không có.

## Bổ sung: guard ở chiều thất bại

Đã thử: xoá dòng `-- fixture: valid/word.json` trong file sinh ra thì `cargo test -p envelope --test pgtap_fixtures` thất bại ("missing [\"valid/word.json\"]") và `scripts/pack-import-pgtap.sh --check` báo stale; chạy lại generator thì cả hai qua. File sinh ra giống hệt bản đã commit.
