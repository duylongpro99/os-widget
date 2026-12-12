# Báo cáo: lập lại plan nhập gói (pack-import-replan)

Ngày 2026-12-12. Session `pack-import-replan`, supervisor là "Enrichment pipeline roadmap supervisor".

## Kết quả

Plan `plans/261202-1505-enrichment-pipeline/` giờ mang ba quyết định của chủ dự án (ghi ngày 2026-12-12) và quyết định về việc làm live ở phase 6. Plan còn 6 phase, tổng 46h (trước 48h). Phase 7 (trang nhập trên web) đã chuyển sang plan web app thành một follow-up. Phase 1 không đổi.

## Tìm đường ingest

- Bên gọi `POST /vocab/words`: chỉ lệnh `os-widget ingest words|book` (`crates/cli/src/ingest/mod.rs:247`, `:632`, `:934` trong test) và script nghiệm thu `scripts/acceptance-vocab.sh:129-134` (tiêu chí 2 và 3). Không có app, web hay workflow nào gọi.
- Route trong Worker: `crates/worker/src/lib.rs:57`, `:68`, `:79`, `:96-99` cùng test `:148-151`, `:160`, `:174`, `:196`; handler `crates/worker/src/vocab.rs:13-127` (`post`, `parse_batch`, `upsert_args`…) và test `:170-270`. Phần `tick` giữ nguyên.
- Hàm SQL chỉ route này dùng: `vocab_upsert(text, jsonb)` (`supabase/migrations/20261203000000_language_packs.sql:250-289`, quyền `:520-524`; gọi ở `crates/worker/src/vocab.rs:125`). `vocab_tick`, `pack_word_body`, `pack_counts` và hai trigger không gọi nó.
- Test dùng `vocab_upsert`: `supabase/tests/language_packs.test.sql:191-230` (kiểm trigger qua hàm này) và `supabase/tests/vocab_tick.test.sql` (helper `add_words` `:57-59`, phần riêng `:267-312`, quyền `:327-350`).
- Tài liệu nhắc tới: `docs/architecture.md:122`, `:124`, `:160`, `:162`, `:217-226`, `:280`, `:286`, `:303-306`, `:441`; `docs/setup-guide.md:101`, `:199`. `docs/roadmap.md` là lịch sử, để nguyên.

## Bước gỡ bỏ theo phase

| Phase | Việc gỡ | Effort |
|---|---|---|
| 2 | Migration `20261213000000_pack_import.sql` drop `vocab_upsert`; down script tạo lại nó cùng quyền; chuyển các kiểm tra trigger sang insert trực tiếp, xoá test riêng của hàm, sửa `plan(n)` | 9h → 10h |
| 3 | Xoá route `/vocab/words` và phần POST của `vocab.rs`; test `POST /vocab/words` trả 404; sửa comment trong `crates/envelope` | 5h → 5.5h |
| 4 | Xoá `crates/cli/src/ingest/**`, fixtures `book/` và `dictionary/`, lệnh `Ingest` trong `main.rs`; chuyển `FakeServer` sang test của `pack`; test CLI từ chối `ingest`; bỏ tiêu chí 2, 3 của `scripts/acceptance-vocab.sh` | 10h → 11.5h |
| 6 | Sửa docs (architecture §3.2, §4.1, §4.4, §8; setup-guide bảng token, mục 4, mục mới "Nhập gói từ file"); tiêu chí mới C7 kiểm live (404, CLI từ chối, `vocab_upsert` không còn, cron vẫn gửi); session tự làm backup, kiểm `migration list`, push, deploy; cuối cùng unpublish và xoá `import-test` | 5h → 6h |

Phase 1 (7h) và phase 5 (6h) không đổi.

## Thay đổi khác trong plan.md

Thêm mục "Decisions (owner, 2026-12-12, after the first planning pass)"; bỏ hàng phase 7 và tiêu chí C6; thêm C7; Non-goals ghi export và trang web là follow-up; mục "Follow-ups" có lệnh `pack export`; Unresolved questions còn "None"; thêm ghi chú file dùng chung với plan web app; một dòng revision history.

## Plan web app

- Tạo `plans/261202-1503-multi-user-web-app/followup-pack-import-web-page.md` (nội dung phase 7 cũ, không phải phase nên `ak plan` không theo dõi).
- `plan.md`: thêm một gạch đầu dòng trong "Extension points for the pipeline plan" và mục mới "Follow-ups". Không đổi gì khác.

## Kiểm tra

`ak plan validate` OK cho cả hai plan. Mọi đường dẫn nêu trong phase đều có trên main hoặc được đánh dấu Create. Không chạy test (brief không yêu cầu).

## Câu hỏi còn mở

1. Phase 3 của plan web app vẫn liệt kê `POST /vocab/words` "as today". Brief không cho sửa plan đó, nên plan nhập gói chỉ ghi "plan nào merge sau thì bỏ dòng đó". Đề xuất: supervisor cho sửa một dòng ở phase 3 web app khi tiện, hoặc để nguyên như ghi chú hiện tại.
