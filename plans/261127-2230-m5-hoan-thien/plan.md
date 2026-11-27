---
title: "M5: Hoàn thiện"
description: "Hoàn thành Giai đoạn 5 của roadmap: app báo rõ khi server không phản hồi hoặc token sai, cài và chạy trên MacBook và Mac mini, kiểm các mục còn hoãn bằng máy thứ hai thật, tích hợp ba bên gửi thật, hướng dẫn cài đặt và thêm loại nội dung, theo dõi mức dùng Cloudflare và Supabase một tuần; đạt đủ bảy tiêu chí PRD §10 trên cả hai máy."
status: pending
priority: P1
effort: 34h
branch: main
tags: [feature, macos, swift, cli, ops, docs]
blockedBy: []
blocks: []
created: 2026-11-27
---

# M5: Hoàn thiện

## Overview

Hoàn thành Giai đoạn 5 của [roadmap](../../docs/roadmap.md#giai-đoạn-5-hoàn-thiện) trên nền M1 đến M4 đã nghiệm thu ([M2](../261123-1547-m2-menu-bar-app/plan.md), [M3](../261124-1415-m3-widget/plan.md), [M4](../261124-1415-m4-vocab/plan.md)). Kết thúc plan này, app chạy hằng ngày trên MacBook và Mac mini, báo rõ khi server không phản hồi hoặc token sai, ba bên gửi thật (nhóm agent blog, Hermes, bộ sinh từ vựng) gửi vào cùng một kênh, có hướng dẫn cài đặt, cấu hình token và thêm loại nội dung, và một tuần theo dõi cho thấy mức dùng Cloudflare và Supabase nằm trong hạn mức miễn phí.

Thiết kế theo [architecture.md](../../docs/architecture.md) §3.3 (thêm `kind`), §4.1 (mã lỗi 401, 403, 502), §5 và §6 (vòng sync, hàng đợi, log), §8 (hạn mức), §9 (rủi ro ký và tạm dừng project). Yêu cầu theo [prd.md](../../docs/prd.md) §8 (ràng buộc), §10 (bảy tiêu chí), §11.

Trạng thái lúc viết plan (2026-11-27): `main` tại `947feae`, đã push. `cargo test --workspace` 197, `swift test` 188, pgTAP 69 pass. Live: Worker với Cron Trigger `*/5 * * * *`, 62 từ trong `vocab_words`, `vocab_interval_minutes` 60, `vocab_priority` `normal`. App cài lại trên MacBook ngày 2026-11-27 21:53:57. Chưa có Mac mini.

## Preconditions

1. Worker `https://os-widget.longdaobk17.workers.dev` vẫn qua `scripts/acceptance-server.sh`; `cargo test --workspace` (197), `swift test` (188) và `supabase test db` (69) pass trên `main` tại `947feae`.
2. Bước đánh dấu **[operator]** chỉ chạy khi supervisor đã hỏi và operator đồng ý: deploy, đổi `settings` hay dữ liệu live, tạo hoặc đổi token, cấu hình bên gửi, sửa repo khác hoặc `~/.hermes`, cài app.
3. Phase cần Mac mini (đánh dấu **[Mac mini]**) chỉ mở khi operator báo máy sẵn sàng (câu hỏi 1).
4. Phase 7 chỉ mở sau kiểm ngày 8 của thử nghiệm A (2026-11-30, Phase 5), vì kết quả đó chọn nhánh ký và cài.

## Done means

Điều kiện hoàn thành của roadmap Giai đoạn 5: **đạt đủ bảy tiêu chí ở PRD §10 trên cả hai máy.** "Trên cả hai máy" nghĩa là mỗi tiêu chí có bằng chứng trên MacBook và trên Mac mini; tiêu chí nói "máy khác" hay "máy kia" được kiểm theo cả hai chiều.

| # | Tiêu chí PRD §10 | Cách kiểm ở M5 |
|---|---|---|
| 1 | Lệnh publish từ máy khác làm popup hiện trên MacBook trong 5 giây | Publish bằng CLI trên Mac mini, `popup.shown latency_ms` trên MacBook ≤ 5000; chiều ngược lại: publish trên MacBook, popup trên Mac mini. |
| 2 | Cùng mục đó ở đầu widget và đầu danh sách | Trên cả hai máy, `widget.timeline … top=<id>` và danh sách, cỡ vừa và cỡ lớn. |
| 3 | Đã đọc trên MacBook thành đã đọc trên Mac mini | Bấm trên MacBook (danh sách và widget) thì Mac mini đổi; và ngược lại. Thay cho thiết bị giả bằng API của M2 và M3. |
| 4 | Tắt mạng, publish ba mục, bật lại: đủ ba, không trùng | `scripts/acceptance-menu-bar.sh 4` trên MacBook với Mac mini publish, rồi trên Mac mini với MacBook publish. |
| 5 | Thẻ từ vựng đủ trường FR-15 và phát âm được | Đã đạt trên MacBook (M4); kiểm lại trên Mac mini, kể cả thẻ do cron gửi. |
| 6 | Mục `kind` lạ hiện `title` và `summary` | `scripts/acceptance-menu-bar.sh 6` trên Mac mini (MacBook đã đạt ở M2). |
| 7 | Sau một tuần chạy, mức dùng vẫn trong hạn mức miễn phí | Tuần chính thức với hai máy và ba bên gửi thật, đọc mỗi ngày bằng `scripts/usage-report.sh` và trang Usage. |

Thêm: app báo rõ khi server không phản hồi và khi token sai; checklist 10 của M2 (đăng xuất rồi đăng nhập, app tự chạy) đạt trên cả hai máy; `cargo test --workspace`, `cargo clippy --workspace -- -D warnings`, `swift test` pass; `scripts/acceptance-server.sh` vẫn pass; docs ghi đúng những gì đã làm.

### Ánh xạ yêu cầu sang phase

| Yêu cầu | Phase |
|---|---|
| Roadmap: cài và chạy trên cả MacBook và Mac mini | 5 (chọn nhánh ký), 6 (MacBook), 7 (Mac mini) |
| Roadmap: kiểm tiêu chí 4 của Giai đoạn 2 (PRD §10.4) còn hoãn | 10 (script), 11 (hai chiều) |
| Roadmap: app báo rõ khi server không phản hồi hoặc token sai | 1 (mã), 6 (kiểm trên app thật), 11 (kiểm trên Mac mini) |
| Roadmap: tích hợp nhóm agent blog | 8 |
| Roadmap: tích hợp Hermes | 9 |
| Roadmap: tích hợp bộ sinh từ vựng | 9 (xác nhận `vocab_tick` là bên gửi, câu hỏi 4), 11 (thẻ cron trên Mac mini) |
| Roadmap: hướng dẫn cài đặt, cấu hình token, thêm loại nội dung mới | 12 |
| Roadmap: theo dõi mức dùng Cloudflare và Supabase trong một tuần | 4 (script, đọc nền), 13 (tuần chính thức, kết luận) |
| PRD §10.1 đến §10.6 trên cả hai máy | 10, 11 |
| PRD §10.7 | 4, 13 |
| Hoãn từ M2: PRD §10.4 với máy thứ hai thật (`scripts/acceptance-menu-bar.sh 4`) | 11 |
| Hoãn từ M2: checklist 10, đăng xuất rồi đăng nhập | 5 (MacBook), 7 (Mac mini) |
| Hoãn từ M2: kiểm ngày 8 của thử nghiệm A (2026-11-30) và nhánh ký, cài, vị trí kho | 5; Phase 7 theo nhánh |
| Hoãn từ M2: "+N" của popup đếm cả mục đã xoá | 2 |
| Hoãn từ M3: thao tác trong widget đồng bộ sang Mac mini thật | 11 |
| Phát hiện M4: URL audio của dictionaryapi.dev trả 403 | 3 (theo câu hỏi 5) |
| Phát hiện M3: poll ban đêm cách 15–18 phút thay vì 5 | Ngoài phạm vi, có lý do (mục "Out of scope"); Phase 11 ghi khoảng poll trên máy thức |

## Phases

| # | Phase | Status | Máy và cổng | Phụ thuộc |
|---|-------|--------|---|---|
| 1 | [App báo lỗi server và token](./phase-01-bao-loi-server-va-token.md) | Pending | MacBook, bắt đầu ngay | Không |
| 2 | [Popup "+N" chỉ đếm mục còn hiện](./phase-02-popup-dem-muc-con-hien.md) | Completed | MacBook, bắt đầu ngay | Không |
| 3 | [`audio_url` không tải được](./phase-03-audio-url-khong-tai-duoc.md) | Pending | MacBook, bắt đầu ngay; bước live **[operator]** | Câu hỏi 5 |
| 4 | [Script theo dõi mức dùng và đọc nền](./phase-04-theo-doi-muc-dung.md) | Pending | MacBook, bắt đầu ngay; token đọc **[operator]** | Câu hỏi 6 |
| 5 | [Kiểm A ngày 8, checklist 10 và chọn nhánh cài](./phase-05-kiem-a-ngay-8-va-chon-nhanh.md) | Pending | MacBook, **[operator]**, ngày 2026-11-30 | 2026-11-30 |
| 6 | [Cài lại MacBook và kiểm báo lỗi, "+N"](./phase-06-cai-lai-macbook.md) | Pending | MacBook, **[operator]** | 1, 2, 5 |
| 7 | [Cài Mac mini](./phase-07-cai-mac-mini.md) | Pending | **[Mac mini]**, **[operator]** | 5, 6; câu hỏi 1 |
| 8 | [Tích hợp nhóm agent blog](./phase-08-tich-hop-blog.md) | Pending | Repo `cris_blog`, **[operator]** | Câu hỏi 2 |
| 9 | [Tích hợp Hermes và bộ sinh từ vựng](./phase-09-tich-hop-hermes-va-tu-vung.md) | Pending | `~/.hermes`, **[operator]** | Câu hỏi 3, 4 |
| 10 | [Script nghiệm thu hai máy](./phase-10-script-nghiem-thu-hai-may.md) | Pending | MacBook, bắt đầu ngay | Câu hỏi 1 (cách nối) |
| 11 | [Nghiệm thu PRD §10.1–10.6 trên hai máy](./phase-11-nghiem-thu-hai-may.md) | Pending | **[Mac mini]**, **[operator]** | 7, 10; 8 và 9 cho mục bên gửi |
| 12 | [Hướng dẫn cài đặt, token và loại mới](./phase-12-huong-dan.md) | Pending | Tài liệu | 1, 7, 8, 9 |
| 13 | [Tuần theo dõi mức dùng và đóng Giai đoạn 5](./phase-13-tuan-theo-doi-va-dong.md) | Pending | **[operator]** | 4, 7, 8, 9, 11, 12 |

```text
Bắt đầu ngay:  1 ──┐
               2 ──┼──> 6 ──> 7 ──┬──> 11 ──┐
2026-11-30:    5 ──┘      ▲       │     ▲   │
                          │       │    10   │
Mac mini sẵn sàng ────────┼───────┘         ├──> 13
               3 (câu 5)  │                 │
               4 (câu 6) ─┼─────────────────┤
               8 (câu 2) ─┼──> 12 ──────────┤
               9 (câu 3,4)┘                 │
```

Gợi ý xếp lịch với tối đa 3 session song song (quyết định của operator 2026-11-24): đợt 1 chạy 1, 2 và 4; đợt 2 chạy 3, 10 và 8 hoặc 9 (khi operator đã trả lời câu hỏi); ngày 2026-11-30 chạy 5; rồi 6; 7 khi có Mac mini; 11; 12; 13 khi tuần theo dõi xong. Model cho worker: strongest `opus`, default `sonnet`, cheaper `haiku` (quyết định của operator).

### Nhánh theo kết quả thử nghiệm A (2026-11-30)

| Kết quả kiểm ngày 8 | Phase 5 làm gì | Phase 7 cài Mac mini thế nào |
|---|---|---|
| A đạt: app còn mở, widget còn đọc App Group | Ghi kết quả; không đổi mã. | Như MacBook: `xcodegen generate`, build Release ký Personal Team `22LZWPB3XL` với `-allowProvisioningUpdates`, copy vào `/Applications`; kho `store.json` trong group container (`StoreLocation.appGroup`). Không build lại định kỳ. |
| A trượt vì app không mở sau khoảng 7 ngày (chữ ký hoặc profile hết hạn) | Thêm `scripts/build-install-macos.sh` (build Release, gỡ bản cũ, copy, mở lại, kiểm `codesign`), theo quyết định của operator ở câu hỏi 4 của M2. Cài lại MacBook bằng script đó. | Cài bằng cùng script; mỗi máy chạy lại script mỗi tuần (Phase 12 ghi chu kỳ, architecture §9). Kho vẫn trong group container. |
| A trượt vì App Group không còn đọc được, app vẫn chạy | Dừng và hỏi: nhánh này bỏ entitlement `application-groups`, `StoreLocation` dùng Application Support và widget lấy ảnh chụp qua localhost (architecture §6), đổi thiết kế M3. Supervisor lập plan riêng trước khi mở Phase 6. | Chờ plan riêng. |

### Sở hữu file

| Phase | Sở hữu (tạo hoặc sửa) |
|---|---|
| 1 | Dưới `apps/macos/OSWidgetKit/`: `Sources/OSWidgetKit/Sync/SyncStatus.swift` (mới), `Sources/OSWidgetKit/Sync/SyncEngine.swift`, `Tests/OSWidgetKitTests/SyncStatusTests.swift` (mới), `Tests/OSWidgetKitTests/SyncEngineTests.swift`. Dưới `apps/macos/App/`: `SyncWiring.swift`, `MenuBar/MenuBarController.swift`, `MenuBar/StatusMenu.swift`, `MenuBar/ItemListView.swift`, `Settings/SettingsWindow.swift` |
| 2 | `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/PopupPolicy.swift`, `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PopupPolicyTests.swift`, `apps/macos/App/Popup/PopupController.swift`, `apps/macos/App/Popup/PopupContentView.swift` |
| 3 | `crates/cli/src/ingest/dictionary.rs`, `crates/cli/src/ingest/mod.rs`, `crates/cli/tests/fixtures/dictionary/*` khi cần; `plans/261127-2230-m5-hoan-thien/reports/audio-url.md`; bước live trên `vocab_words` |
| 4 | `scripts/usage-report.sh` (mới), `scripts/testdata/usage-*.json` (mới), `plans/261127-2230-m5-hoan-thien/reports/usage-week.md` |
| 5 | `plans/261122-0754-m0-kiem-chung-worker-rust/reports/a-c-results.md`, `plans/261127-2230-m5-hoan-thien/reports/a-day-8.md`; chỉ ở nhánh "app không mở": `scripts/build-install-macos.sh` (mới) |
| 6 | `plans/261127-2230-m5-hoan-thien/reports/macbook-install.md` |
| 7 | `plans/261127-2230-m5-hoan-thien/reports/mac-mini-install.md`; ở nhánh "app không mở" có thể sửa `scripts/build-install-macos.sh` |
| 8 | Repo `/Users/onedayin20902/personal/agent/cris_blog` (ngoài repo này, **[operator]**); `plans/261127-2230-m5-hoan-thien/reports/producer-blog.md` |
| 9 | `~/.hermes` (ngoài repo này, **[operator]**); `plans/261127-2230-m5-hoan-thien/reports/producer-hermes-vocab.md` |
| 10 | `scripts/acceptance-two-macs.sh` (mới) |
| 11 | `plans/261127-2230-m5-hoan-thien/reports/acceptance-two-macs.md` |
| 12 | `docs/setup-guide.md` (mới), `apps/macos/README.md`, `docs/architecture.md` (§3.3 trỏ sang hướng dẫn, §9 chu kỳ build lại nếu có) |
| 13 | `plans/261127-2230-m5-hoan-thien/reports/usage-week.md` (phần kết luận), `docs/roadmap.md`, `docs/architecture.md` (§8, §9), `docs/prd.md` (trạng thái) |

Phase 1 và 2 cùng nằm trong `apps/macos` nhưng không chung file, nên chạy song song được; cook đến sau rebase trước khi commit. Phase 12 và 13 cùng sửa `docs/architecture.md`: chạy nối tiếp. Không phase nào khác sửa `docs/**`.

## Thiết kế đã chốt

- **Trạng thái kết nối là dữ liệu, không là log.** `SyncEngine` báo một `SyncStatus` sau mỗi vòng: `ok`, `offline` (mạng của máy không có), `serverUnreachable` (lỗi mạng hoặc 5xx, 408, 429 liên tiếp trong khi máy có mạng), `authFailed` (401 hoặc 403), `notConfigured`. App hiện trạng thái này ở icon (biểu tượng cảnh báo thay dấu báo), dòng đầu menu chuột phải và đầu danh sách; không mở popup cho lỗi. Ngưỡng ở câu hỏi 7.
- **"+N" đếm tập id, không đếm số.** `PopupPolicy` giữ tập id đang hiện; `merge` hợp hai tập; mục đã đọc, đã xoá hoặc hết hạn rời tập trước khi đếm.
- **Máy thứ hai thật thay thiết bị giả.** Script nghiệm thu hai máy chạy trên một máy, in lệnh cho máy kia và, khi có SSH (câu hỏi 1), tự chạy lệnh và đọc log máy kia qua SSH.
- **Bên gửi dùng đúng hợp đồng hiện có.** Mọi bên gửi gọi `POST /items` bằng token publish, qua CLI `os-widget publish` hoặc `curl` với envelope `notification`; không thêm endpoint, `kind` hay token mới. Mỗi bên gửi có `source` và tiền tố `dedupe_key` riêng: `cris-blog` và `blog:<slug>`, `hermes` và `hermes:<job>:<run>`, `vocab-cron` (đã có).

## Scope Challenge

- Có sẵn: `APIError.isAuthFailure` và `isTemporary` (`Sync/APIClient.swift`), dòng log `sync.auth_failed` và `sync.retry`; `PopupPolicy.merge`; `scripts/acceptance-menu-bar.sh 4` đã in lệnh cho máy khác; `scripts/acceptance-widget.sh read`; CLI `os-widget publish`; Cron Trigger từ vựng đang chạy.
- Phạm vi: đúng sáu gạch đầu dòng và điều kiện "Hoàn thành khi" của Giai đoạn 5, cộng các mục hoãn từ M2, M3 và ba phát hiện. Giữ nguyên phạm vi (HOLD).
- Độ phức tạp: 13 phase, mỗi phase một cook session; khoảng 15 file trong repo, hai thay đổi ngoài repo do operator duyệt, không crate mới, không phụ thuộc Swift ngoài, không đổi API hay schema server.

## Out of scope

- **Poll ban đêm cách 15–18 phút** ([reload-day.md](../261124-1415-m3-widget/reports/reload-day.md)). Các vòng đó nằm trong lúc máy ngủ (22:47 tới 07:20 ngày 24–25/11, theo `realtime.state` và `pmset`): `Task.sleep` của poll không chạy khi máy ngủ, các vòng thấy được là lần thức tối của hệ thống. Khi máy thức, poll đúng 5 phút; sau khi thức, vòng sync đầu áp mọi mục bỏ lỡ (đã kiểm ở M2 và M3). NFR-1 và NFR-2 chỉ áp dụng khi app chạy và máy thức. Phase 11 ghi khoảng poll đo được trên Mac mini thức làm bằng chứng; chỉ mở việc mới nếu máy thức mà poll vẫn thưa hơn 5 phút.
- iPhone, Windows, tài khoản Apple trả phí (roadmap "Sau này"), trừ khi nhánh A buộc phải đổi và operator quyết.
- Đổi API, schema hay envelope; `kind` mới cho bên gửi (bên gửi dùng `notification`).
- Endpoint sức khoẻ riêng cho app; app suy trạng thái từ vòng sync hiện có.
- API từ điển khác hay nguồn audio khác cho thẻ `vocab` (Phase 3 chỉ xử lý URL không tải được).
- Bảng điều khiển theo dõi chạy liên tục; theo dõi là script đọc mỗi ngày trong tuần đo.

## Constraints

- Chỉ gói miễn phí của Cloudflare, Supabase và Apple (PRD §2, §8).
- Không commit token, khoá hay `.env`. Token publish trên máy nằm trong Keychain hoặc secret của nơi chạy bên gửi, không nằm trong file của repo; script chỉ đọc qua biến môi trường. Kiểm bằng `git grep -nE 'sb_secret_[A-Za-z0-9]{8,}|eyJhbGci[A-Za-z0-9_-]{20,}' -- ':!.claude'`.
- Log không ghi token hay nội dung mục (architecture §6).
- Không làm hỏng `scripts/acceptance-server.sh`, `scripts/acceptance-menu-bar.sh`, `scripts/acceptance-widget.sh`, `scripts/acceptance-vocab.sh`.
- Sửa repo khác, `~/.hermes`, secret GitHub, `settings` hay dữ liệu live là bước **[operator]**; sao lưu dữ liệu trước mọi thay đổi dữ liệu live.
- Tối đa 3 session song song; push `main` sau mỗi milestone được nghiệm thu (quyết định của operator 2026-11-24 14:12).

## Stop and ask only if

- Kết quả A ngày 8 rơi vào nhánh "App Group không còn đọc được" hoặc một nhánh không có trong bảng.
- Mac mini không ký được bằng Personal Team `22LZWPB3XL` (Apple ID khác, giới hạn thiết bị của tài khoản miễn phí).
- Một tiêu chí chỉ đạt được nếu đổi API hoặc schema của architecture §4.
- Bên gửi không có điểm nối nào gọi được CLI hoặc HTTP mà không sửa lõi của repo đó.
- Mức dùng một ngày bất kỳ vượt 50% một hạn mức miễn phí.

## Câu hỏi cần operator trả lời

Gửi cho supervisor `supervisor-project` ngày 2026-11-27. Chưa có câu trả lời.

| # | Câu hỏi | Đề xuất | Phase bị ảnh hưởng | Trạng thái |
|---|---|---|---|---|
| 1 | Mac mini sẵn sàng khi nào, nối tới bằng cách nào, và đã có gì trên máy? | Sau 2026-11-30 (sau kiểm A). Mac mini chạy macOS 26, cài Xcode cùng bản với MacBook, đăng nhập cùng Apple ID để Team ID vẫn là `22LZWPB3XL`; bật Remote Login (SSH) với khoá của MacBook để script nghiệm thu đọc log máy kia; operator ngồi trước máy hoặc dùng Screen Sharing cho các bước cần mắt. Cài Rust trên Mac mini để có CLI (`cargo install --path crates/cli`). | 7, 10, 11 | Chờ |
| 2 | Nhóm agent blog gửi thông báo vào lúc nào? | Khi GitHub App mở pull request trên nhánh `agent/post/<slug>` (lúc agent viết xong và chủ blog cần đọc): một workflow GitHub Actions trong `cris_blog` gửi `notification` `source` `cris-blog`, liên kết tới pull request, `dedupe_key` `blog:<slug>:pr`. Token publish là secret `OS_WIDGET_PUBLISH_TOKEN` của repo. Không sửa Worker `cris-mcp`. | 8 | Chờ |
| 3 | Hermes gửi gì và qua đường nào? Hermes chạy trên máy nào? | Hermes chạy ở nơi hiện tại (`~/.hermes` trên MacBook). Bắt đầu với các cron job đang gửi kết quả sang Discord: thêm một bước gửi `notification` tóm tắt (`source` `hermes`, `title` là tên job, `summary` là dòng kết quả đầu) bằng `os-widget publish`, token publish đặt trong `~/.hermes/.env`. Phase 9 đọc điểm nối của Hermes trước rồi trình cách nối cụ thể cho operator duyệt. | 9 | Chờ |
| 4 | "Bộ sinh từ vựng" là Cron Trigger `vocab_tick` đã chạy từ M4, hay một bộ sinh khác ngoài repo? | Là `vocab_tick` (bên gửi nội bộ, architecture §4.4). M5 không viết bộ sinh mới; Phase 9 xác nhận nó chạy đúng `settings` (60 phút, `normal`) suốt tuần đo, và nạp thêm từ khi gần hết vòng là việc của operator. | 9, 11 | Chờ |
| 5 | Làm gì với `audio_url` của dictionaryapi.dev đang trả 403? | Lệnh `ingest` chỉ giữ `audio_url` khi tải thử được (GET có `Range`, 2xx hoặc 206 và `Content-Type` `audio/*`); một lần dọn live đặt `audio_url` về rỗng cho các từ có URL không tải được (sao lưu `vocab_words` trước, **[operator]**). Thẻ vẫn phát âm bằng bộ đọc hệ thống như hiện nay, chỉ bỏ lần thử tải hỏng. Phương án khác: giữ nguyên (đường dự phòng đã chạy đúng). | 3 | Chờ |
| 6 | Tuần theo dõi mức dùng bắt đầu ngày nào, đọc bằng gì, ngưỡng nào? | Đọc nền mỗi ngày từ 2026-11-28 trên MacBook. Tuần chính thức cho PRD §10.7 là 7 ngày bắt đầu ngày Mac mini cài xong và ba bên gửi đã nối. Đọc bằng `scripts/usage-report.sh` (Cloudflare GraphQL với một API token chỉ đọc Account Analytics do operator tạo và cất trong Keychain; Supabase qua `SUPABASE_DB_URL`) cộng số Realtime và egress chép từ trang Usage. Đạt khi mọi ngày dưới hạn mức, không có lần chạy `exceededCpu`; cảnh báo và hỏi khi một ngày vượt 50% một hạn mức. | 4, 13 | Chờ |
| 7 | Khi nào app coi là "server không phản hồi", và báo ở đâu? | Lỗi mạng hoặc 5xx, 408, 429 liên tiếp từ 2 phút trở lên trong khi máy có mạng: icon đổi sang biểu tượng cảnh báo, menu và đầu danh sách ghi "Không kết nối được server, lần cuối thành công HH:MM". 401 hoặc 403: báo ngay "Token sai hoặc hết hiệu lực" kèm nút mở Cài đặt. Không có mạng: ghi "Ngoại tuyến", không cảnh báo. Không mở popup cho lỗi. Hết lỗi ở vòng thành công kế tiếp. | 1, 6 | Chờ |

## Operator answers

Chưa có.

<!-- slug: m5-hoan-thien -->
