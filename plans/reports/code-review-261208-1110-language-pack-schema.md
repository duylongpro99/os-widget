# Review nhánh `feat/language-pack-schema`

Ngày 2026-12-08, session `schema-review`, theo brief của `enrichment-pipeline-spvs`.

## Kết quả

Nhánh đúng với hợp đồng dữ liệu trong plan schema và không có lỗi chặn. Đã gộp `--no-ff` vào `main` (merge
`5fcf399`), kèm một commit sửa nhỏ trên nhánh. Migration live `20261203000000_language_packs.sql` không đổi
một byte (`git diff 0c607c7 -- supabase/migrations/` rỗng). Ba điểm cần một migration sau xử lý được ghi ở cuối,
không cái nào cần quyết định của operator.

- Head đã review: `0c607c7` (7 commit, `38c0d09` … `0c607c7`), trên `main` `b4ae27e`.
- Commit sửa: `7389f1a` docs(journals): bỏ tiêu đề và dòng chân lặp hai lần trong journal cook schema.
- `cargo test --workspace -j 4 -- --test-threads=2`: nhánh 218 pass, 0 fail (206 cũ cộng 12 test envelope mới);
  `main` sau khi gộp: 218 pass.
- `supabase db reset && supabase test db` (stack cục bộ, chạy từ worktree): `Files=2, Tests=120, Result: PASS`.

## Đã kiểm

| Phần | Kết luận |
|---|---|
| Migration: ba bảng, ràng buộc, index | Khớp bảng Schema của phase 1. `target_langs` kiểm cả null lẫn định dạng; `sources` phải là mảng. |
| Chuyển `vocab_words` | Khoá `exclusive` trong khối `DO`, so số từ và số `context`, lệch thì huỷ cả migration; bỏ `translations` khi chép. |
| Quy tắc `entry` | Trigger `before insert or update of entry` bỏ khoá `translations`; trigger `after update of entry` (chỉ khi `entry` thật sự đổi) đưa bản dịch về `pending`, xoá `error`, lọc `reviewed_fields` theo đường dẫn còn trong `entry` mới. Đúng cho mọi bên ghi, có test cho cả ghi trực tiếp. Với `insert … on conflict do update`, `excluded` đã qua trigger before insert nên khoá bị bỏ ở cả hai nhánh. |
| `vocab_upsert` | Cùng chữ ký, cùng ngữ nghĩa với bản cũ (giữ `added_at`, `sent_at`, `context`; lần xuất hiện cuối thắng), ghi vào gói `english` với `done`, không nhắc `sent_at`. |
| `pack_word_body` | `entry - 'translations'` cộng bản dịch `done` có `lang` trong `target_langs`; `having count(*) > 0` làm khoá vắng mặt khi không có dòng nào, nên body cũ giữ nguyên. |
| `pack_counts` | Đủ mọi trạng thái kể cả 0, gồm ngôn ngữ đích và ngôn ngữ đã có dòng, `null` cho gói lạ; có test. |
| `vocab_tick` | Đối chiếu từng nhánh với bản trong `20261124000000_vocab.sql`: cùng settings, khoá advisory, `not_due`, xoay vòng, dedupe key, TTL. Khác có chủ đích và đã ghi trong docs: chỉ gói `published` và từ `done`, xoay vòng chỉ xoá `sent_at` trong gói `published`, từ vừa gửi so theo cặp (gói, từ). |
| Quyền | Ba bảng thu hồi mọi quyền của `anon`, `authenticated` và bật RLS không chính sách; sáu hàm thu hồi `execute` của `public, anon, authenticated`, bốn hàm gọi được cấp cho `service_role`. Có test pgTAP. |
| Script gỡ | `vocab_upsert` và `vocab_tick` chép đúng nguyên văn bản cũ (so bằng `diff`); xoá phiên bản khỏi `schema_migrations`; phần dữ liệu mất được ghi ở đầu file. |
| Envelope | `translations` là `BTreeMap`, bỏ qua khi rỗng; quy tắc mã ngôn ngữ, `gloss` một dòng, số nghĩa và số ví dụ khớp bản gốc; lỗi nêu đúng trường có tiền tố `body.`. `POST /items` lưu body đã serialize lại (`crates/worker/src/items.rs:59-61`), nên câu trong docs "body đó tới client nguyên vẹn" đúng. |
| Script | `usage-report.sh` đếm `pack_words` và `pack_word_translations`; `acceptance-vocab.sh` đọc bảng gói và chỉ xoá từ `acceptance*` có `added_at` từ lúc chạy. Không còn chỗ nào ngoài `plans/` và migration cũ nhắc `vocab_words`. |
| Docs | `architecture.md` 4.4 và `setup-guide.md` mục 6 khớp mã: `SUPABASE_URL` nằm trong `wrangler.toml`, secret `SUPABASE_SERVICE_ROLE_KEY` được đọc ở `crates/worker/src/supabase.rs:45`, `config.toml` trỏ tới `seed.sql` chưa có. |
| Trạng thái plan | `plan.md` `completed`, ba phase `Completed`, mọi bước `[x]`, khớp những gì có trên nhánh; không sửa. |

## Điểm chưa sửa (nằm trong migration live, cần migration sau)

1. **`entry` không bị buộc là object JSON.** Đã thử trên stack cục bộ: `entry` là chuỗi thì trigger lỗi
   `cannot delete from scalar`; `entry` là mảng `[1,2]` với `done` được nhận, và `pack_word_body` trả
   `[1, 2, {}]`, một body mà `vocab_tick` sẽ gửi đi. Hôm nay chỉ `vocab_upsert` (đã qua `check_vocab`) ghi, nên
   chưa xảy ra. Đề xuất: migration của plan pipeline thêm
   `check (entry is null or jsonb_typeof(entry) = 'object')` vào `pack_words`.
2. **`dedupe_key` của `vocab_tick` không có gói.** Hai gói `published` có cùng một từ được chọn trong cùng một
   phút sẽ cho `duplicate`. Với một gói như hiện nay không xảy ra. Đề xuất: bộ gửi theo người dùng của plan web
   app đưa id gói (hoặc người dùng) vào khoá.
3. **Hình dạng `pack_word_translations.meanings` không được cơ sở dữ liệu kiểm.** Số nghĩa và số ví dụ khớp
   bản gốc chỉ được bảo đảm ở crate `envelope`. Đề xuất: pipeline dựng body đầy đủ và chạy `check_vocab` trước
   khi đặt `status = 'done'`; có thể thêm một check trong migration của pipeline nếu muốn chặn ở tầng dữ liệu.

Nhỏ, không cần làm: `provider` nhận chuỗi rỗng; ví dụ dịch rỗng không bị chặn (spec chỉ đòi đúng số lượng);
`updated_at` của `language_packs` không có trigger tự cập nhật.

## Kiểm tra

- Nhánh (`7389f1a`): cargo 218 pass; pgTAP 120 pass.
- `main` sau khi gộp (`5fcf399`): cargo 218 pass, 0 fail.
- Migration live trên `main` giống hệt bản của nhánh ở `0c607c7`.

## Dọn dẹp

Worktree `/Users/onedayin20902/personal/os-widget-lp` và nhánh cục bộ `feat/language-pack-schema` đã xoá;
nhánh remote `origin/feat/language-pack-schema` giữ nguyên, không push `main`. `git branch -d` từ chối vì nhánh remote chưa có commit `7389f1a`; sau khi `git merge-base --is-ancestor` xác nhận nhánh đã nằm trong `main`, nhánh cục bộ được xoá bằng `-D`. Stack Supabase cục bộ không chạy
trước khi bắt đầu nên đã `supabase stop`. Không đọc hay in secret nào.
