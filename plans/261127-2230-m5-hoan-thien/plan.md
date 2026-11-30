---
title: "M5: Hoàn thiện"
description: "Hoàn thành Giai đoạn 5 của roadmap trên MacBook: app báo rõ khi server không phản hồi hoặc token sai, kèm circuit breaker và giới hạn tần suất; tích hợp ba bên gửi thật; hướng dẫn cài đặt, token và thêm loại nội dung; theo dõi mức dùng Cloudflare và Supabase một tuần; PRD §10 kiểm trên MacBook. Mac mini đã được operator bỏ khỏi plan (2026-11-27)."
status: in-progress
priority: P1
effort: 31h
branch: main
tags: [feature, macos, swift, cli, ops, docs]
blockedBy: []
blocks: []
created: 2026-11-27
---

# M5: Hoàn thiện

## Overview

Hoàn thành Giai đoạn 5 của [roadmap](../../docs/roadmap.md#giai-đoạn-5-hoàn-thiện) trên nền M1 đến M4 đã nghiệm thu ([M2](../261123-1547-m2-menu-bar-app/plan.md), [M3](../261124-1415-m3-widget/plan.md), [M4](../261124-1415-m4-vocab/plan.md)). Kết thúc plan này, app chạy hằng ngày trên MacBook; báo rõ khi server không phản hồi hoặc token sai và không gọi dồn khi server lỗi (circuit breaker, giới hạn tần suất); ba bên gửi thật (nhóm agent blog, Hermes, bộ sinh từ vựng) gửi vào cùng một kênh; có hướng dẫn cài đặt, cấu hình token và thêm loại nội dung; một tuần theo dõi cho thấy mức dùng Cloudflare và Supabase nằm trong hạn mức miễn phí.

**Không có máy thứ hai.** Operator bỏ Mac mini khỏi plan ngày 2026-11-27 (D37: "bỏ mac mini check ra khỏi kế hoạch"). Các tiêu chí PRD §10 được kiểm trên MacBook; "máy khác" là máy chạy bên gửi thật (runner GitHub Actions của blog, nơi chạy Hermes). Phần chỉ máy thứ hai chứng minh được nằm ở "Out of scope", và Phase 12 ghi điều này vào roadmap Giai đoạn 5.

Thiết kế theo [architecture.md](../../docs/architecture.md) §3.3 (thêm `kind`), §4.1 (mã lỗi 401, 403, 502), §5 và §6 (vòng sync, hàng đợi, Realtime, log), §8 (hạn mức), §9 (rủi ro ký và tạm dừng project). Yêu cầu theo [prd.md](../../docs/prd.md) §8, §10, §11.

Trạng thái lúc viết plan (2026-11-27): `main` tại `947feae`, đã push. `cargo test --workspace` 197, `swift test` 188, pgTAP 69 pass. Live: Worker với Cron Trigger `*/5 * * * *`, 62 từ trong `vocab_words`, `vocab_interval_minutes` 60, `vocab_priority` `normal`. App cài lại trên MacBook ngày 2026-11-27 21:53:57.

## Preconditions

1. Worker `https://os-widget.longdaobk17.workers.dev` vẫn qua `scripts/acceptance-server.sh`; `cargo test --workspace`, `swift test` và `supabase test db` pass trên `main`.
2. Bước đánh dấu **[operator]** chỉ chạy khi supervisor đã hỏi và operator đồng ý: deploy, đổi `settings` hay dữ liệu live, tạo hoặc đổi token, cấu hình bên gửi, sửa repo khác hoặc `~/.hermes`, cài app.
3. Phase 6 chỉ mở sau kiểm ngày 8 của thử nghiệm A (2026-11-30, Phase 5), vì kết quả đó chọn cách ký và cài lại MacBook.

## Done means

Điều kiện hoàn thành của roadmap Giai đoạn 5, theo D37: **đạt bảy tiêu chí ở PRD §10 trên MacBook**, với bên gửi thật làm "máy khác".

| # | Tiêu chí PRD §10 | Cách kiểm ở M5 (MacBook) |
|---|---|---|
| 1 | Lệnh publish từ máy khác làm popup hiện trên MacBook trong 5 giây | Mục do runner GitHub Actions (workflow blog) và do Hermes gửi: `popup.shown latency_ms` ≤ 5000 (Phase 11). |
| 2 | Cùng mục đó ở đầu widget và đầu danh sách | `scripts/acceptance-widget.sh 2` và mục của bên gửi thật ở đầu widget, đầu danh sách (Phase 11). |
| 3 | Đã đọc trên MacBook thành đã đọc trên Mac mini | Thiết bị kia vẫn giả bằng API với token client: `scripts/acceptance-menu-bar.sh 3`, `scripts/acceptance-widget.sh read` (Phase 11). Mac thứ hai thật: không còn trong phạm vi. |
| 4 | Tắt mạng, publish ba mục, bật lại: đủ ba, không trùng | MacBook tắt Wi-Fi; operator chạy workflow blog ba lần từ điện thoại (runner GitHub là máy khác); bật lại: ba mục, mỗi mục một lần (Phase 11). |
| 5 | Thẻ từ vựng đủ trường FR-15 và phát âm được | Đã đạt ở M4; kiểm lại thẻ `vocab-cron` sau Phase 3, bấm trên popup và danh sách (Phase 11). |
| 6 | Mục `kind` lạ hiện `title` và `summary` | `scripts/acceptance-menu-bar.sh 6` trên bản cuối (Phase 11). |
| 7 | Sau một tuần chạy, mức dùng vẫn trong hạn mức miễn phí | Tuần chính thức 7 ngày từ khi blog và Hermes đã nối (D42), đọc mỗi ngày bằng `scripts/usage-report.sh` và trang Usage (Phase 4, 13). |

Thêm: app báo rõ khi server không phản hồi và khi token sai, có circuit breaker và giới hạn tần suất (D43); checklist 10 của M2 (đăng xuất rồi đăng nhập, app tự chạy) đạt trên MacBook; `cargo test --workspace`, `cargo clippy --workspace -- -D warnings`, `swift test` pass; `scripts/acceptance-server.sh` vẫn pass; docs ghi đúng những gì đã làm, kể cả việc bỏ máy thứ hai.

### Ánh xạ yêu cầu sang phase

| Yêu cầu | Phase |
|---|---|
| Roadmap: cài và chạy trên MacBook (Mac mini bỏ theo D37) | 5 (chọn nhánh ký), 6 (cài lại), 12 (ghi D37 vào roadmap) |
| Roadmap: kiểm tiêu chí 4 của Giai đoạn 2 (PRD §10.4) còn hoãn | 11 (bên gửi thật làm máy khác); Mac thứ hai thật: Out of scope |
| Roadmap: app báo rõ khi server không phản hồi hoặc token sai | 1 (trạng thái), 7 (circuit breaker, giới hạn tần suất, D43), 6 (kiểm trên app thật) |
| Roadmap: tích hợp nhóm agent blog | 8 |
| Roadmap: tích hợp Hermes | 9 |
| Roadmap: tích hợp bộ sinh từ vựng | 9 (xác nhận `vocab_tick`, D40), 11 (thẻ cron) |
| Roadmap: hướng dẫn cài đặt, cấu hình token, thêm loại nội dung mới | 12 |
| Roadmap: theo dõi mức dùng Cloudflare và Supabase trong một tuần | 4 (script, đọc nền), 13 (tuần chính thức, kết luận) |
| PRD §10.1 đến §10.6 | 11 |
| PRD §10.7 | 4, 13 |
| Hoãn từ M2: PRD §10.4 với máy khác (`scripts/acceptance-menu-bar.sh 4`) | 11 (runner GitHub làm máy khác) |
| Hoãn từ M2: checklist 10, đăng xuất rồi đăng nhập | 5 |
| Hoãn từ M2: kiểm ngày 8 của thử nghiệm A (2026-11-30) và nhánh ký, cài, vị trí kho | 5, rồi 6 theo nhánh |
| Hoãn từ M2: "+N" của popup đếm cả mục đã xoá | 2 (xong) |
| Hoãn từ M3: thao tác trong widget đồng bộ sang Mac mini | Out of scope (D37); 11 kiểm thao tác widget tới server |
| Phát hiện M4: URL audio của dictionaryapi.dev trả 403 | 3 (D41) |
| Phát hiện M3: poll ban đêm cách 15–18 phút thay vì 5 | Out of scope, có lý do |

## Phases

| # | Phase | Status | Máy và cổng | Phụ thuộc |
|---|-------|--------|---|---|
| 1 | [App báo lỗi server và token](./phase-01-bao-loi-server-va-token.md) | Completed | MacBook, bắt đầu ngay | Không |
| 2 | [Popup "+N" chỉ đếm mục còn hiện](./phase-02-popup-dem-muc-con-hien.md) | Completed | MacBook, bắt đầu ngay | Không |
| 3 | [`audio_url` không tải được](./phase-03-audio-url-khong-tai-duoc.md) | Completed | MacBook, bắt đầu ngay; bước live **[operator]** | Không |
| 4 | [Script theo dõi mức dùng và đọc nền](./phase-04-theo-doi-muc-dung.md) | In progress | MacBook, bắt đầu ngay; token đọc **[operator]** | Không |
| 5 | [Kiểm A ngày 8, checklist 10 và chọn nhánh cài](./phase-05-kiem-a-ngay-8-va-chon-nhanh.md) | Completed | MacBook, **[operator]**, ngày 2026-11-30 | 2026-11-30 |
| 6 | [Cài lại MacBook và kiểm báo lỗi, circuit breaker, "+N"](./phase-06-cai-lai-macbook.md) | Completed | MacBook, **[operator]** | 1, 2, 5, 7 |
| 7 | [Circuit breaker và giới hạn tần suất khi server lỗi](./phase-07-circuit-breaker-va-gioi-han-tan-suat.md) | Completed | MacBook | 1 (cùng `SyncEngine.swift`) |
| 8 | [Tích hợp nhóm agent blog](./phase-08-tich-hop-blog.md) | Completed | Repo `cris_blog`, **[operator]** | Không |
| 9 | [Tích hợp Hermes và bộ sinh từ vựng](./phase-09-tich-hop-hermes-va-tu-vung.md) | Completed | `~/.hermes`, **[operator]** | Không |
| 11 | [Nghiệm thu PRD §10.1–10.6 trên MacBook](./phase-11-nghiem-thu-tren-macbook.md) | Completed | MacBook, **[operator]** | 3, 6, 8, 9 |
| 12 | [Hướng dẫn cài đặt, token và loại mới](./phase-12-huong-dan.md) | Completed | Tài liệu | 1, 5, 7, 8, 9 |
| 13 | [Tuần theo dõi mức dùng và đóng Giai đoạn 5](./phase-13-tuan-theo-doi-va-dong.md) | Pending | **[operator]** | 4, 8, 9, 11, 12 |

Số phase giữ như bản đầu để brief của các session đang chạy không lệch: số 10 (script hai máy) đã bỏ, số 7 (trước là cài Mac mini) nay là circuit breaker, số 11 nay là nghiệm thu trên MacBook.

```text
Bắt đầu ngay:  1 ──> 7 ──┐
               2 (xong) ─┤
2026-11-30:    5 ────────┴──> 6 ──┐
               3 ─────────────────┼──> 11 ──┐
               8 ─────────────────┤         ├──> 13
               9 ─────────────────┘         │
               4 (đọc nền từ 28/11) ────────┤
               1, 5, 7, 8, 9 ──> 12 ────────┘
```

Gợi ý xếp lịch với tối đa 3 session song song (quyết định của operator 2026-11-24): ngay bây giờ 1, 4 và 3; khi 1 merge thì 7; 8 và 9 xen vào khi có chỗ (cần operator cho bước ngoài repo); ngày 2026-11-30 chạy 5; rồi 6; 11; 12; 13 khi tuần theo dõi đủ 7 ngày. Model cho worker: strongest `opus`, default `sonnet`, cheaper `haiku` (quyết định của operator).

### Nhánh theo kết quả thử nghiệm A (2026-11-30)

| Kết quả kiểm ngày 8 | Phase 5 làm gì | Phase 6 cài lại MacBook thế nào |
|---|---|---|
| A đạt: app còn mở, widget còn đọc App Group | Ghi kết quả; không đổi mã. | Theo `apps/macos/README.md`: build Release ký Personal Team `22LZWPB3XL` với `-allowProvisioningUpdates`, copy vào `/Applications`; kho `store.json` trong group container (`StoreLocation.appGroup`). Không build lại định kỳ. |
| A trượt vì app không mở sau khoảng 7 ngày (chữ ký hoặc profile hết hạn) | Thêm `scripts/build-install-macos.sh` (build Release, gỡ bản cũ, copy, mở lại, kiểm `codesign`), theo câu hỏi 4 của M2. | Cài bằng script đó; chạy lại mỗi tuần (Phase 12 ghi chu kỳ, architecture §9). |
| A trượt vì App Group không còn đọc được, app vẫn chạy | Dừng và hỏi: nhánh này bỏ entitlement `application-groups`, `StoreLocation` dùng Application Support và widget lấy ảnh chụp qua localhost (architecture §6), đổi thiết kế M3. Supervisor lập plan riêng. | Chờ plan riêng. |

### Sở hữu file

| Phase | Sở hữu (tạo hoặc sửa) |
|---|---|
| 1 | Dưới `apps/macos/OSWidgetKit/`: `Sources/OSWidgetKit/Sync/SyncStatus.swift` (mới), `Sources/OSWidgetKit/Sync/SyncEngine.swift`, `Tests/OSWidgetKitTests/SyncStatusTests.swift` (mới), `Tests/OSWidgetKitTests/SyncEngineTests.swift`. Dưới `apps/macos/App/`: `SyncWiring.swift`, `MenuBar/MenuBarController.swift`, `MenuBar/StatusMenu.swift`, `MenuBar/ItemListView.swift`, `Settings/SettingsWindow.swift` |
| 2 | Xong: `Popup/PopupPolicy.swift`, `PopupPolicyTests.swift`, `App/Popup/PopupController.swift` |
| 3 | `crates/cli/src/ingest/dictionary.rs`, `crates/cli/src/ingest/mod.rs`, `crates/cli/tests/fixtures/dictionary/*` khi cần; `reports/audio-url.md`; bước live trên `vocab_words` |
| 4 | `scripts/usage-report.sh` (mới), `scripts/testdata/usage-*.json` (mới), `reports/usage-week.md` |
| 5 | `plans/261122-0754-m0-kiem-chung-worker-rust/reports/a-c-results.md`, `reports/a-day-8.md`; chỉ ở nhánh "app không mở": `scripts/build-install-macos.sh` (mới) |
| 6 | `reports/macbook-install.md` |
| 7 | Dưới `apps/macos/OSWidgetKit/`: `Sources/OSWidgetKit/Sync/CircuitBreaker.swift` (mới), `Sources/OSWidgetKit/Sync/RequestBudget.swift` (mới), `Sources/OSWidgetKit/Sync/SyncEngine.swift`, `Sources/OSWidgetKit/Sync/SyncStatus.swift`, `Sources/OSWidgetKit/Sync/APIClient.swift`, `Sources/OSWidgetKit/Sync/HTTPTransport.swift`, `Sources/OSWidgetKit/Sync/RealtimeSignal.swift`, `Tests/OSWidgetKitTests/CircuitBreakerTests.swift` (mới), `Tests/OSWidgetKitTests/RequestBudgetTests.swift` (mới), `Tests/OSWidgetKitTests/SyncEngineTests.swift`, `Tests/OSWidgetKitTests/RealtimeSignalTests.swift`; `apps/macos/App/MenuBar/StatusMenu.swift` |
| 8 | Repo `/Users/onedayin20902/personal/agent/cris_blog` (ngoài repo này, **[operator]**); `reports/producer-blog.md` |
| 9 | `~/.hermes` (ngoài repo này, **[operator]**); `reports/producer-hermes-vocab.md` |
| 11 | `reports/acceptance-macbook.md` |
| 12 | `docs/setup-guide.md` (mới), `apps/macos/README.md`, `docs/architecture.md` (§3.3, §6, §9), `docs/roadmap.md` (Giai đoạn 2, 3, 5) |
| 13 | `reports/usage-week.md` (phần kết luận), `docs/roadmap.md`, `docs/architecture.md` (§8, §9), `docs/prd.md` (trạng thái) |

`reports/` là `plans/261127-2230-m5-hoan-thien/reports/`. Phase 1 và 7 cùng sửa `SyncEngine.swift`, `SyncStatus.swift` và `StatusMenu.swift`: chạy nối tiếp, 7 sau 1. Phase 12 và 13 cùng sửa `docs/roadmap.md` và `docs/architecture.md`: chạy nối tiếp. Không phase nào khác sửa `docs/**`.

## Thiết kế đã chốt

- **Trạng thái kết nối là dữ liệu, không là log.** `SyncEngine` báo một `SyncStatus` sau mỗi vòng: `ok`, `offline`, `serverUnreachable` (lỗi tạm thời liên tiếp từ 2 phút khi máy có mạng, hoặc circuit đang mở), `authFailed` (401, 403), `notConfigured`. Icon cảnh báo, dòng đầu menu và đầu danh sách ghi trạng thái kèm giờ thành công gần nhất; token sai có nút mở Cài đặt; không popup cho lỗi (D43 "A").
- **Circuit breaker và giới hạn tần suất** (D43). Hiện nay mọi trigger bỏ qua backoff 2–60 s và gọi server ngay. Phase 7 thêm: mở circuit sau 5 vòng hỏng liên tiếp khi máy có mạng; nghỉ `min(30 s × 2^k, 15 phút)` nhân jitter [0,8; 1,2], tôn trọng `Retry-After` của 429 và 503; một vòng thử khi hết nghỉ; token sai thì dừng tới khi đổi cấu hình, thử lại mỗi 30 phút; token bucket 20 request, nạp 1 mỗi 6 giây cho mọi request tới Worker; Realtime nối lại có jitter, tối đa 20 lần mở socket mỗi 60 phút.
- **"+N" đếm tập id** (Phase 2, đã xong).
- **Bên gửi dùng đúng hợp đồng hiện có.** Mọi bên gửi gọi `POST /items` bằng token publish, qua CLI `os-widget publish` hoặc `curl` với envelope `notification`; không thêm endpoint, `kind` hay token mới. `source` và tiền tố `dedupe_key`: `cris-blog` và `blog:<slug>:pr` (D38), `hermes` và `hermes:<job>:<run>` (D39), `vocab-cron` (đã có, D40).

## Scope Challenge

- Có sẵn: `APIError.isAuthFailure` và `isTemporary`, backoff vòng 2–60 s, backoff Realtime 1–60 s (`ReconnectPolicy`), dòng log `sync.auth_failed` và `sync.retry`; `scripts/acceptance-menu-bar.sh` và `scripts/acceptance-widget.sh`; CLI `os-widget publish`; Cron Trigger từ vựng đang chạy.
- Phạm vi: sáu gạch đầu dòng của Giai đoạn 5 trừ phần máy thứ hai (D37), cộng circuit breaker và giới hạn tần suất (D43), các mục hoãn của M2, M3 và ba phát hiện. Giữ nguyên phạm vi đã chốt (HOLD).
- Độ phức tạp: 12 phase (một đã xong), mỗi phase một cook session; khoảng 18 file trong repo, hai thay đổi ngoài repo do operator duyệt, không crate mới, không phụ thuộc Swift ngoài, không đổi API hay schema server.

## Out of scope

- **Mac thứ hai** (D37, 2026-11-27). Không còn được chứng minh trong M5: PRD §10.3 với Mac thứ hai thật (vẫn chỉ thiết bị giả bằng API như M2); PRD §10.4 với một Mac khác chạy CLI (thay bằng runner GitHub Actions); thao tác trong widget đồng bộ sang Mac khác (hoãn từ M3); mọi tiêu chí "trên cả hai máy" của roadmap Giai đoạn 5. Phase 12 ghi điều này vào roadmap.
- **Poll ban đêm cách 15–18 phút** ([reload-day.md](../261124-1415-m3-widget/reports/reload-day.md)). Các vòng đó nằm trong lúc máy ngủ (22:47 tới 07:20 ngày 24–25/11, theo `realtime.state` và `pmset`): `Task.sleep` của poll không chạy khi máy ngủ, các vòng thấy được là lần thức tối của hệ thống. Khi máy thức, poll đúng 5 phút; sau khi thức, vòng sync đầu áp mọi mục bỏ lỡ (đã kiểm ở M2 và M3). NFR-1 và NFR-2 chỉ áp dụng khi app chạy và máy thức.
- iPhone, Windows, tài khoản Apple trả phí (roadmap "Sau này"), trừ khi nhánh A buộc phải đổi và operator quyết.
- Đổi API, schema hay envelope; `kind` mới cho bên gửi (bên gửi dùng `notification`).
- Endpoint sức khoẻ riêng cho app; app suy trạng thái từ vòng sync hiện có.
- API từ điển khác hay nguồn audio khác cho thẻ `vocab`.
- Bảng điều khiển theo dõi chạy liên tục; theo dõi là script đọc mỗi ngày.

## Constraints

- Chỉ gói miễn phí của Cloudflare, Supabase và Apple (PRD §2, §8).
- Không commit token, khoá hay `.env`. Token publish trên máy nằm trong Keychain hoặc secret của nơi chạy bên gửi; script chỉ đọc qua biến môi trường. Kiểm bằng `git grep -nE 'sb_secret_[A-Za-z0-9]{8,}|eyJhbGci[A-Za-z0-9_-]{20,}' -- ':!.claude'`.
- Log không ghi token hay nội dung mục (architecture §6).
- Không làm hỏng `scripts/acceptance-server.sh`, `scripts/acceptance-menu-bar.sh`, `scripts/acceptance-widget.sh`, `scripts/acceptance-vocab.sh`.
- Sửa repo khác, `~/.hermes`, secret GitHub, `settings` hay dữ liệu live là bước **[operator]**; sao lưu dữ liệu trước mọi thay đổi dữ liệu live.
- Tối đa 3 session song song; push `main` sau mỗi milestone được nghiệm thu (quyết định của operator 2026-11-24 14:12).

## Stop and ask only if

- Kết quả A ngày 8 rơi vào nhánh "App Group không còn đọc được" hoặc một nhánh không có trong bảng.
- Một tiêu chí chỉ đạt được nếu đổi API hoặc schema của architecture §4.
- Bên gửi không có điểm nối nào gọi được CLI hoặc HTTP mà không sửa lõi của repo đó.
- Mức dùng một ngày bất kỳ vượt 50% một hạn mức miễn phí.
- Số trong thiết kế circuit breaker (5 vòng, 30 s đến 15 phút, 20 request, 20 lần mở socket mỗi giờ) làm một tiêu chí NFR trượt khi server khoẻ.

## Câu hỏi cần operator trả lời

Gửi cho supervisor `supervisor-project` ngày 2026-11-27 khoảng 22:15. Đã trả lời hết (xem "Operator answers").

| # | Câu hỏi | Đề xuất | Phase bị ảnh hưởng | Trạng thái |
|---|---|---|---|---|
| 1 | Mac mini sẵn sàng khi nào, nối tới bằng cách nào, và đã có gì trên máy? | Sau 2026-11-30; macOS 26, Xcode, cùng Apple ID (Team `22LZWPB3XL`), SSH với khoá của MacBook, Rust cho CLI. | 7, 10, 11 (bản đầu) | Đã trả lời (D37): bỏ Mac mini khỏi plan |
| 2 | Nhóm agent blog gửi thông báo vào lúc nào? | Khi GitHub App mở pull request trên `agent/post/<slug>`: workflow trong `cris_blog` gửi `notification` `source` `cris-blog`, liên kết tới PR, `dedupe_key` `blog:<slug>:pr`, secret `OS_WIDGET_PUBLISH_TOKEN`. | 8 | Đã trả lời (D38): theo đề xuất |
| 3 | Hermes gửi gì và qua đường nào? Hermes chạy trên máy nào? | Hermes giữ ở `~/.hermes` trên MacBook; các cron job đã chọn gửi `notification` (`source` `hermes`) bằng `os-widget publish`, token trong `~/.hermes/.env`; Phase 9 đọc điểm nối trước rồi trình cách nối cụ thể. | 9 | Đã trả lời (D39): theo đề xuất |
| 4 | "Bộ sinh từ vựng" là `vocab_tick` (M4) hay bộ sinh khác? | Là `vocab_tick`; không viết bộ sinh mới; Phase 9 xác nhận nó chạy đúng `settings`. | 9, 11 | Đã trả lời (D40): theo đề xuất |
| 5 | Làm gì với `audio_url` của dictionaryapi.dev đang trả 403? | `ingest` chỉ giữ URL tải được; dọn live một lần các URL dictionaryapi.dev (sao lưu trước, **[operator]**). | 3 | Đã trả lời (D41): theo đề xuất |
| 6 | Tuần theo dõi mức dùng bắt đầu ngày nào, đọc bằng gì, ngưỡng nào? | Đọc nền mỗi ngày từ 2026-11-28; `scripts/usage-report.sh` (Cloudflare GraphQL với token chỉ đọc trong Keychain, Supabase qua `SUPABASE_DB_URL`) cộng Realtime và egress từ trang Usage; đạt khi dưới hạn mức và không có `exceededCpu`; hỏi khi một ngày vượt 50%. | 4, 13 | Đã trả lời (D42): theo đề xuất, tuần chính thức không chờ Mac mini |
| 7 | Khi nào app coi là "server không phản hồi", và báo ở đâu? | Lỗi liên tiếp ≥ 2 phút khi máy có mạng: icon cảnh báo, menu và đầu danh sách ghi giờ thành công gần nhất; 401/403: "Token sai" ngay kèm nút mở Cài đặt; không mạng: "Ngoại tuyến"; không popup. | 1, 6 | Đã trả lời (D43): theo đề xuất, thêm circuit breaker và giới hạn tần suất |

## Operator answers

Ngày 2026-11-27 22:19, operator trả lời qua supervisor `supervisor-project` (sổ quyết định của supervisor). Câu trả lời nguyên văn trong ngoặc kép.

| # | Câu trả lời | Thay đổi trong plan |
|---|---|---|
| 1 (D37) | "bỏ mac mini check ra khỏi kế hoạch" | Bỏ phase cài Mac mini, script hai máy và nghiệm thu hai máy. Số 7 nay là circuit breaker, số 10 bỏ, số 11 nay là nghiệm thu PRD §10.1–10.6 trên MacBook với bên gửi thật làm "máy khác". Done means và bảng ánh xạ viết lại cho MacBook; phần không còn được chứng minh ghi ở "Out of scope"; Phase 12 ghi D37 vào roadmap Giai đoạn 5 và "Hoàn thành khi". |
| 2 (D38) | "A" | Không, Phase 8 như đề xuất. Thêm chạy tay (`workflow_dispatch`, input `slug`) cho PRD §10.4 ở Phase 11. |
| 3 (D39) | "A" | Không, Phase 9 như đề xuất. |
| 4 (D40) | "A" | Không, Phase 9 chỉ xác nhận `vocab_tick`. |
| 5 (D41) | "A" | Phase 3 làm đủ: kiểm audio khi `ingest` và dọn live một lần; bỏ nhánh "giữ nguyên". |
| 6 (D42) | "A, không có mac mini trong plan nữa nên có thể điều chỉnh tuần chính thức" | Đọc nền từ 2026-11-28; tuần chính thức 7 ngày bắt đầu khi blog và Hermes đã nối (`vocab_tick` đã chạy), không chờ Mac mini (Phase 4, 13). |
| 7 (D43) | "A. Chúng ta chúng ta cũng phải support circuit breaker vaf rate limit khi server looix" | Phase 1 giữ quy tắc A. Thêm Phase 7 (circuit breaker và giới hạn tần suất, số và test cụ thể), sau Phase 1 vì cùng sửa `SyncEngine.swift`; Phase 6 kiểm nó trên app thật; Phase 12 ghi vào hướng dẫn và architecture §6. |

## Validation Log

### Session 1 (2026-11-27)

Bảy câu trả lời đã ghi. Câu 1 đổi phạm vi (bỏ máy thứ hai) và câu 7 thêm một phase mã; các câu còn lại theo đề xuất. Whole-plan sweep: không phase nào còn tham chiếu Mac mini ngoài phần ghi lý do bỏ; phụ thuộc trong frontmatter khớp bảng phase.

<!-- slug: m5-hoan-thien -->
