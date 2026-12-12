# Nghiệm thu trên live: nhập gói từ file

Ngày 2026-12-12, giờ Asia/Saigon. Session `pack-import-p06-live`. Project Supabase `gykrhmpliphrcpiryzuq`, Worker `os-widget`. Mã trên `main` ở `3584b9a` (phase 1–5 đã gộp); commit docs của phase này là `0cabdc3`.

Kết quả: migration `20261213000000_pack_import.sql` đã lên live, Worker mới đã deploy, app mới đã cài, và C1, C2, C3, C4, C5, C7 đều đạt. Không request nào của Worker kết thúc `exceededCpu`. Gói thử `import-test` và thẻ gửi tay đã xoá.

Không có token, khoá, URL Worker hay chuỗi kết nối nào trong báo cáo này. CLI được gọi với `OS_WIDGET_SERVER` và `OS_WIDGET_PUBLISH_TOKEN` đặt ngay trên lệnh, token đọc từ Keychain service `os-widget-publish-token` (xoá thẻ dùng `os-widget-client-token`) theo `docs/setup-guide.md` mục 2. CLI là bản build `cargo build -p cli --release` của `main`; bản trong `~/.cargo/bin` không bị thay. Các file thử nằm trong scratchpad của session, không vào repo.

## Các bước live

| Bước | Thời điểm | Kết quả |
|---|---|---|
| 1. Cài app (`docs/setup-guide.md` §1, Release) | 19:49:31–19:50:14 | `BUILD SUCCEEDED`; `codesign --verify` ok; entitlements có `app-sandbox`, `network.client`, `application-groups`; `pluginkit` liệt kê đúng một plug-in trong `/Applications/What's up.app`. Bản cũ sao lưu ở `/var/folders/0n/9rp1_nfn2yv4stdvyz6tzx_r0000gn/T/tmp.eenhYEtKUv`. Không có hộp thoại Keychain. |
| 2. Nối project | 19:51 | Checkout chính chưa link: chạy `supabase link --project-ref gykrhmpliphrcpiryzuq` (§6 bước 1). |
| 3. Sao lưu | 19:51 | `~/backups/os-widget/before-pack-import-schema.sql` (24.384 byte, có `vocab_upsert`) và `~/backups/os-widget/before-pack-import-data.sql` (192.013 byte, INSERT của `events`, `items`, `language_packs`, `pack_words`, `settings`), mode 600, ngoài repo. |
| 4. Chặn trước khi đẩy | 19:51 | Xem dưới đây: chỉ `20261213000000` là bản chỉ có ở local; dry run chỉ liệt kê `20261213000000_pack_import.sql`. Đã báo supervisor trước khi đẩy. |
| 5. `supabase db push --linked` | 19:52:11–19:52:19 | `Applying migration 20261213000000_pack_import.sql...`; sau đó `migration list` có `20261213000000` ở cả hai cột. |
| 6. `npx wrangler deploy` (crates/worker) | 19:52:29–19:52:57 | Version `e4654744-0a87-49bb-b37e-0b2d4975efd4`; 708,38 KiB, gzip 232,38 KiB; khởi động 6 ms; cron `*/5 * * * *`. |
| 7. `wrangler tail --format json` | 19:53–20:09 | Chạy nền suốt phần nghiệm thu, đã dừng; `pgrep -fl "wrangler\|workerd"` trống. |

`supabase migration list --linked` trước khi đẩy:

```
local           remote          time
20261122000000  20261122000000  2026-11-22 00:00:00
20261123000000  20261123000000  2026-11-23 00:00:00
20261124000000  20261124000000  2026-11-24 00:00:00
20261203000000  20261203000000  2026-12-03 00:00:00
20261213000000  (trống)         2026-12-13 00:00:00
```

`supabase db push --dry-run --linked`:

```
Would push these migrations:
 • 20261213000000_pack_import.sql
```

## C1: chiều dịch của gói, file sai chiều bị từ chối

```
$ os-widget pack create import-test --name "Import test" --source en --target vi
import-test (Import test)
direction:    en → vi
status:       draft
items:        0
translations:
  vi: done 0, pending 0, failed 0
exit=0
$ os-widget pack import ja-mismatch.json --dry-run      # file target_lang "ja", 2 mục
invalid import file: 1 error
  target_lang: must be one of the target languages of the pack: vi
exit=2
$ os-widget pack import ja-mismatch.json
invalid import file: 1 error
  target_lang: must be one of the target languages of the pack: vi
exit=2
$ os-widget pack status import-test
...
items:        0
  vi: done 0, pending 0, failed 0
```

**ĐẠT.** `pack status` hiện `en → vi`; file `ja` bị từ chối cả khi nhập thật, gói vẫn 0 mục.

## C2: mẫu `.xlsx` và `.json`

```
$ os-widget pack template tpl.xlsx --pack import-test
wrote tpl.xlsx for pack import-test (en → vi): fill it, then run `os-widget pack import tpl.xlsx --dry-run`
$ os-widget pack template tpl.json --pack import-test
wrote tpl.json for pack import-test (en → vi): fill it, then run `os-widget pack import tpl.json --dry-run`
$ os-widget pack import tpl.xlsx --dry-run
dry run, nothing written: would add 3, update 0, leave 0 unchanged, reset 0 other-language translations
$ os-widget pack import tpl.json --dry-run
dry run, nothing written: would add 3, update 0, leave 0 unchanged, reset 0 other-language translations
```

`tpl.json` có `serendipity` (word), `break the ice` (idiom), `heavy rain` (collocation) và qua `docs/schemas/pack-import.schema.json` (jsonschema, Draft 2020-12). **ĐẠT.**

## C3: nhập 20 mục, nhập lại, sửa một mục

`items20.xlsx`: 5 word (một mục có 2 nghĩa), 5 phrase, 5 idiom, 5 collocation, mọi ô định dạng Text. `items20-edited.xlsx` chỉ đổi `gloss` của `a piece of cake`.

```
$ os-widget pack import items20.xlsx --dry-run          # 19:54:16
dry run, nothing written: would add 20, update 0, leave 0 unchanged, reset 0 other-language translations
$ os-widget pack import items20.xlsx                    # 19:54:16
added 20, updated 0, unchanged 0, other-language translations reset 0
$ os-widget pack import items20.xlsx                    # 19:54:17
added 0, updated 0, unchanged 20, other-language translations reset 0
$ os-widget pack import items20-edited.xlsx             # 19:54:18
added 0, updated 1, unchanged 19, other-language translations reset 0
$ os-widget pack status import-test
items:        20
  vi: done 20, pending 0, failed 0
```

**ĐẠT.**

## C4: file có ba dòng hỏng

`broken3.xlsx` là `items20-edited.xlsx` với ba lỗi: `meticulous` (word) không có `ipa`, `look forward to` có `gloss` chỉ là khoảng trắng, `make a decision` có `kind` `proverb`.

```
$ os-widget pack import broken3.xlsx --dry-run
invalid import file: 3 errors
  items!R3 (ipa): is required
  items!R9 (gloss): is required
  items!R19 (kind): must be word, phrase, idiom or collocation
exit=2
$ os-widget pack import broken3.xlsx
(cùng ba lỗi)
exit=2
$ supabase db query --linked "select count(*) as words, (select count(*) from public.pack_word_translations ...) as translations from public.pack_words ... where p.slug = 'import-test'"
words 20, translations 20
$ os-widget pack import items20-edited.xlsx --dry-run
dry run, nothing written: would add 0, update 0, leave 20 unchanged, reset 0 other-language translations
```

Dòng 3, 9 và 19 đúng là dòng của ba mục đó (mục `candid` có hai nghĩa chiếm dòng 5 và 6). Số dòng SQL không đổi và nội dung không đổi (dry run của file trước đó báo 20 `unchanged`). **ĐẠT.**

## Mở rộng: ngôn ngữ đích thứ hai

```
$ os-widget pack targets import-test vi,ja
direction:    en → vi, ja
$ os-widget pack import ja2.json                         # 2 mục, phần nguồn giống hệt file vi
added 0, updated 2, unchanged 0, other-language translations reset 0
$ os-widget pack status import-test
direction:    en → vi, ja
  ja: done 2, pending 0, failed 0
  vi: done 20, pending 0, failed 0
```

Kiểm thêm cảnh báo khi file đích thứ hai lệch phần nguồn (`strong coffee` có thêm `context`):

```
$ os-widget pack import ja-changed-source.json
added 0, updated 1, unchanged 0, other-language translations reset 1
warning: 1 translation into other languages went back to pending, because the source part of its item differs from the pack. A file for another target language must repeat the source columns exactly; import those languages again to restore them.
  (status: ja done 3; vi done 19, pending 1)
$ os-widget pack import items20-edited.xlsx             # đưa phần nguồn về như cũ
added 0, updated 1, unchanged 19, other-language translations reset 1
warning: 1 translation into other languages went back to pending, ...
  (status: ja done 2, pending 1; vi done 20)
```

Hành vi đúng như tài liệu ghi (`docs/setup-guide.md` §7, `docs/architecture.md` §4.4).

## C5: thành ngữ không IPA, không POS trên Mac

`pack publish import-test` lúc 19:55:40. Lần gửi tới hạn duy nhất trong 15 phút (20:05:31, `vocab.tick status=sent`) chọn `truth` của gói `english`, không phải mục của `import-test` (chu kỳ 60 phút, 5 thành ngữ trong 61 mục chưa gửi). Theo quyết định của supervisor, tôi không unpublish gói khác mà gửi tay một thẻ: `os-widget publish --file idiom-envelope.json` lúc 20:06:16, `kind` `vocab`, `source` `import-test`, `title` `hit the nail on the head`, `summary` `(idiom) to say exactly the right thing`, `body` đúng như `pack_word_body` trả cho mục đó (có `kind: idiom`, không có `ipa` và `pos`, `translations.vi`). Id `41a05977-56a3-4908-9428-ad0960930225`.

App nhận thẻ ở vòng sync 20:06:17 (`sync.applied ... new=1`). Popup tự mở **không hiện** vì app đang ở chế độ yên lặng của người dùng (`popup.suppressed reason=quiet`); tôi không đổi cài đặt đó. Thẻ mở rộng giống popup được chụp trong danh sách của thanh menu (mở bằng thao tác accessibility `AXPress` trên icon), và cửa sổ chi tiết mở bằng nút "Mở cửa sổ lớn" cũng qua `AXPress`. Ảnh chụp bằng `screencapture -l <cửa sổ>`, không chụp cả màn hình:

| Nơi | Ảnh | Thấy gì |
|---|---|---|
| Danh sách thanh menu, thẻ mở rộng | [c5-menu-list-expanded-card.png](screenshots/c5-menu-list-expanded-card.png) | Tiêu đề, nhãn `thành ngữ` thay cho IPA, `(thành ngữ) nói trúng tim đen`, nghĩa và ví dụ tiếng Việt |
| Cửa sổ chi tiết | [c5-detail-window.png](screenshots/c5-detail-window.png) | Như trên, ở cửa sổ lớn |
| Widget "What's up" lớn | [c5-widget-whats-up-large.png](screenshots/c5-widget-whats-up-large.png) | Mục mới nhất `hit the nail on the head`, `(idiom) to say exactly the right thing` |
| Widget "What's up" vừa | [c5-widget-whats-up-medium.png](screenshots/c5-widget-whats-up-medium.png) | Như trên, không bị cắt |
| Widget "What's up" nhỏ | [c5-widget-whats-up-small.png](screenshots/c5-widget-whats-up-small.png) | Số mục mới và tiêu đề xuống hai dòng |
| Widget "Từ của giờ này" vừa | [c5-widget-vocab-medium.png](screenshots/c5-widget-vocab-medium.png) | Nhãn `thành ngữ` ở góc, nghĩa tiếng Việt |
| Widget "Từ của giờ này" nhỏ | [c5-widget-vocab-small.png](screenshots/c5-widget-vocab-small.png) | Tiêu đề hai dòng, `thành ngữ`, nghĩa tiếng Việt hai dòng, không tràn |

Cài đặt ngôn ngữ nghĩa là tiếng Việt (mặc định của app), thấy ở nhãn "Nghĩa" và nội dung dịch. Widget trên desktop hiện màu nhạt vì có cửa sổ khác phủ lên; đó là cách macOS vẽ widget desktop khi không ở trước, không phải lỗi. Widget dùng bản dịch của nghĩa đầu tiên, còn danh sách dùng `summary` tiếng Anh do bên gửi đặt, giống thẻ `vocab-cron`. **ĐẠT**, với ghi chú: popup tự mở không được quan sát trực tiếp vì chế độ yên lặng; nội dung popup là cùng thẻ mở rộng đã chụp.

## C7: không còn đường ghi cũ

```
$ curl -s -o /dev/null -w "%{http_code}" -X POST -H "Authorization: Bearer $OS_WIDGET_PUBLISH_TOKEN" "$OS_WIDGET_SERVER/vocab/words"
404
$ os-widget ingest words x.txt
error: unrecognized subcommand 'ingest'
exit=2
$ supabase db query --linked "select to_regprocedure('public.vocab_upsert(text, jsonb)') as vocab_upsert, to_regprocedure('public.pack_import(text, jsonb, boolean)') as pack_import"
vocab_upsert: null, pack_import: "pack_import(text,jsonb,boolean)"
```

Bộ gửi theo chu kỳ vẫn chạy: `wrangler tail` có `vocab.tick status=not_due` lúc 19:55:31 và 20:00:31, `vocab.tick status=sent` lúc 20:05:31; mục mới `truth` (`vocab-cron`, `(noun) True facts, ...`) tạo lúc 13:05:31 UTC. `git grep -nE 'vocab/words|os-widget ingest|vocab_upsert' -- docs/architecture.md docs/setup-guide.md` chỉ còn dòng CPU ở §8 (số đo cũ, ghi là route đã gỡ); cả hai tài liệu ghi nhập file là cách duy nhất đưa mục vào gói. **ĐẠT.**

## CPU của Worker (`wrangler tail`)

Mọi sự kiện trong lúc tail đều `outcome: ok`; không có `exceededCpu`.

| Request | CPU |
|---|---|
| Import 20 mục: dry run / nhập / nhập lại / nhập bản sửa | 3 / 1 / 2 / 15 ms |
| Dry run 2.000 mục hợp lệ (`big2000.json`, 925.461 byte), một lần | 17 ms |
| Import đầu tiên sau deploy (file `ja` 2 mục, 422, isolate lạnh) | 39 ms |
| Các import khác (mẫu, file hỏng, `ja`) | 1–9 ms |
| `GET`, `POST`, `PATCH /packs…` | 1–25 ms |
| Cron `vocab.tick` (3 lần) | 5, 6, 5 ms |
| `POST /vocab/words` (404) | 1 ms |

Vài request vượt 10 ms (isolate lạnh hoặc file lớn) nhưng đều `ok`, giống các số đo trước ở `docs/architecture.md` §8. Không cần hạ trần số mục.

## Test

Phase này không đổi mã sản phẩm (chỉ docs, báo cáo, ảnh). Kết quả test của `main` ở `3584b9a` từ phase 1–5: `cargo test --workspace` 189 qua (1 bỏ qua), `swift test` 519 test trong 46 suite, `supabase test db` 197. Tôi không chạy lại.

## Dọn dẹp

```
$ curl -X DELETE .../items/41a05977-56a3-4908-9428-ad0960930225   (token client từ Keychain)
204
$ os-widget pack unpublish import-test
status:       draft
$ supabase db query --linked "delete from public.language_packs where slug = 'import-test' returning slug"
slug: import-test
$ os-widget pack list
english  English  en → vi  published  58 items
$ supabase db query --linked "select ... packs, live_items, orphan_words"
packs 0, live_items 0, orphan_words 0
```

Không mục nào của `import-test` được bộ gửi chọn trong lúc gói ở `published`. Gói `english` không bị đụng tới (58 mục, như trước). `wrangler tail` đã dừng; không còn tiến trình `wrangler` hay `workerd`; cửa sổ chi tiết của app đã đóng. Checkout chính giờ đã link với project (`supabase/.temp`, bị git ignore).

## Có gì cần đổi khoá

Không. Không token, khoá hay chuỗi kết nối nào bị in ra trong session này.

## Câu hỏi còn mở

Không có.
