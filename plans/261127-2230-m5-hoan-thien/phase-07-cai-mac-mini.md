---
phase: 7
title: "Cài Mac mini"
status: pending
priority: P1
effort: "3h"
dependencies: [5, 6]
---

# Phase 7: Cài Mac mini

**[Mac mini]**, **[operator]**. Mở khi Phase 5 đã chọn nhánh, Phase 6 xong và operator báo Mac mini sẵn sàng (câu hỏi 1).

## Goal

Mac mini chạy cùng bản app với MacBook, có widget cỡ vừa và cỡ lớn trên desktop, token client trong Keychain, kho trong group container, tự chạy khi đăng nhập; và có CLI `os-widget` với token publish lấy từ Keychain để làm "máy khác" ở Phase 11.

## Context

- Ký và quyền: Personal Team `22LZWPB3XL` (`DEVELOPMENT_TEAM` trong `apps/macos/project.yml`), App Sandbox, `network.client`, App Group `22LZWPB3XL.os-widget` (architecture §6). Personal Team gắn với Apple ID, nên Mac mini phải đăng nhập Xcode bằng cùng Apple ID.
- Cấu hình: URL Worker, URL Supabase, khoá publishable trong `UserDefaults`; token client trong Keychain, service `local.oswidget.app`, account `client-token` (`Config/KeychainTokenStore.swift`), nhập ở "Cài đặt…".
- Kho: `StoreLocation.appGroup` (`Config/StoreLocation.swift`) trả group container; Mac mini bắt đầu không có cursor, nên vòng đầu là `GET /items` rồi theo dõi sự kiện (architecture §5).
- CLI: binary `os-widget` (`crates/cli`), URL từ `OS_WIDGET_SERVER`, token chỉ từ `OS_WIDGET_PUBLISH_TOKEN`.

## Nhánh theo Phase 5

| Nhánh | Cách cài trên Mac mini |
|---|---|
| A đạt | Clone repo tại commit của Phase 6, `xcodegen generate`, `xcodebuild … -configuration Release -allowProvisioningUpdates build`, copy app vào `/Applications`, mở. |
| App không mở sau khoảng 7 ngày | `scripts/build-install-macos.sh` từ Phase 5; ghi ngày cài để nhắc chạy lại sau 7 ngày (Phase 12 ghi chu kỳ). |
| App Group | Không mở phase này; chờ plan riêng. |

## Requirements

1. Môi trường: phiên bản macOS, Xcode, xcodegen, Rust; Apple ID trong Xcode cho Team ID `22LZWPB3XL` (`security find-identity -p codesigning -v` có chứng chỉ Apple Development của team đó). Không ghi email hay tên Apple ID vào báo cáo.
2. Cài app theo nhánh; `codesign -d --entitlements -` có sandbox, network client và App Group `22LZWPB3XL.os-widget`.
3. **[operator]** Nhập cấu hình ở Cài đặt; token client dán bằng tay (không qua session, không qua file trong repo).
4. Vòng sync đầu: log `sync.applied` có các mục đang có trên server; danh sách khớp `GET /items` (đếm số mục).
5. Thêm widget cỡ vừa và cỡ lớn; một widget đăng ký; `widget.timeline` có `top` là mục mới nhất.
6. Checklist 10 trên Mac mini: đăng xuất rồi đăng nhập, app tự chạy, không icon Dock.
7. CLI: `cargo install --path crates/cli` (hoặc copy binary build trên MacBook nếu cùng kiến trúc). **[operator]** Cất token publish vào Keychain của Mac mini (ví dụ service `os-widget-cli`, account `publish-token`, nhập bằng `security add-generic-password … -w` không đối số giá trị để tự nhắc); phiên shell đọc bằng `security find-generic-password -w` vào `OS_WIDGET_PUBLISH_TOKEN`. Cùng cách trên MacBook nếu chưa có.
8. Nếu có SSH (câu hỏi 1): từ MacBook chạy được `ssh <mini> log show --last 1m --predicate 'subsystem == "local.oswidget.app"'` không hỏi mật khẩu.

## Files

- Create: `plans/261127-2230-m5-hoan-thien/reports/mac-mini-install.md`
- Modify chỉ ở nhánh "app không mở" khi script cần sửa cho máy thứ hai: `scripts/build-install-macos.sh`

## Steps

- [ ] Gửi trước câu hỏi về Apple ID, Xcode, SSH cho supervisor.
- [ ] Yêu cầu 1 đến 8 theo thứ tự; ghi lệnh và đầu ra rút gọn, không ghi token.
- [ ] Báo supervisor ngày cài xong: đó là ngày bắt đầu tuần theo dõi chính thức nếu ba bên gửi đã nối (câu hỏi 6).

## Validation

- `scripts/acceptance-menu-bar.sh 1` PASS khi chạy trên Mac mini (publish từ chính Mac mini; chiều hai máy kiểm ở Phase 11).
- `scripts/acceptance-widget.sh 2` PASS trên Mac mini.
- Báo cáo ghi commit, nhánh, giờ cài.

## Risks

- Tài khoản miễn phí giới hạn số máy hoặc chứng chỉ: dừng và hỏi (plan "Stop and ask").
- Keychain hỏi quyền mỗi lần app ký lại (follow-ups M2, review Phase 1): ghi lại nếu xảy ra; ở nhánh build lại hằng tuần, đây là việc Phase 12 phải ghi trong hướng dẫn.
- Hai app cùng đọc Realtime: 2 kết nối, trong hạn mức 200 (architecture §8).

## Rollback

Thoát app, xoá `/Applications/OSWidget.app`, gỡ widget, xoá mục Keychain `local.oswidget.app` và `os-widget-cli` trên Mac mini. Không ảnh hưởng MacBook hay server.
