---
phase: 5
title: "Kiểm A ngày 8, checklist 10 và chọn nhánh cài"
status: completed
priority: P1
effort: "2h"
dependencies: []
---

# Phase 5: Kiểm A ngày 8, checklist 10 và chọn nhánh cài

MacBook, **[operator]** (cần mắt người). Chạy ngày **2026-11-30**, không sớm hơn.

## Goal

Có kết quả kiểm ngày 8 của thử nghiệm A và chọn một nhánh ở bảng "Nhánh theo kết quả thử nghiệm A" của plan; checklist 10 của M2 (đăng xuất rồi đăng nhập, app tự chạy) đạt trên MacBook.

## Context

- Việc ngày 2026-11-30 ở [follow-ups M2](../261123-2105-m2-menu-bar-app-supervisor/follow-ups.md), mục "Việc ngày 2026-11-30": mở `/Applications/WidgetProbe.app` và widget "Probe"; kiểm `OSWidget` còn mở, còn đọc `store.json` trong group container.
- Kết quả ghi vào `plans/261122-0754-m0-kiem-chung-worker-rust/reports/a-c-results.md`. Hàng A của `docs/roadmap.md` do Phase 13 cập nhật (Phase 5 không sửa `docs/**`).
- `OSWidget` cài lại ngày 2026-11-27 21:53:57, nên với OSWidget ngày 30 chỉ là ngày 3; WidgetProbe (cài 2026-11-22) mới là phép thử 8 ngày.
- Chạy khi đăng nhập: `App/LaunchAtLogin.swift` (`SMAppService`), log category `login`.

## Requirements

1. Kiểm WidgetProbe: app mở được không, widget "Probe" còn đọc App Group không, `codesign -dv` và `spctl -a -vv` cho app; ghi giờ và đầu ra (không ghi token).
2. Kiểm OSWidget: icon có, `store.json` vẫn được ghi (thời điểm sửa đổi gần nhất), widget vẫn đổi khi có thẻ mới.
3. Chọn nhánh theo bảng của plan và ghi lý do vào `reports/a-day-8.md`.
4. Nhánh "app không mở": thêm `scripts/build-install-macos.sh`: `xcodegen generate`, build Release với `-allowProvisioningUpdates`, thoát app đang chạy, thay `/Applications/OSWidget.app`, mở lại, in `codesign -d --entitlements -` rút gọn (sandbox, network client, App Group). Script không đụng Keychain hay `store.json`. Chạy script cài lại MacBook.
5. Nhánh "App Group": dừng, báo supervisor (plan "Stop and ask").
6. Checklist 10: đăng xuất rồi đăng nhập lại; app tự chạy, có icon, không có icon Dock (`lsappinfo`), log `login` có dòng sau khi đăng nhập, vòng sync đầu chạy.

## Files

- Modify: `plans/261122-0754-m0-kiem-chung-worker-rust/reports/a-c-results.md`
- Create: `plans/261127-2230-m5-hoan-thien/reports/a-day-8.md`
- Create, chỉ ở nhánh "app không mở": `scripts/build-install-macos.sh`

## Steps

- [x] Gửi câu hỏi cho operator qua supervisor trước, rồi mới yêu cầu thao tác (bài học M4: câu hỏi đi chậm).
- [x] Yêu cầu 1 và 2; ghi đầu ra.
- [x] Chọn nhánh; làm yêu cầu 4 nếu cần.
- [x] Checklist 10: không kiểm trên máy thật; operator chấp nhận (chat 2026-11-30 13:23: "cứ approve lần kiểm này quà cho qua"). "A2 done" lúc 13:02 không phải đăng xuất (OSWidget giữ PID 63177, lstart 10:35:53). Tự chạy khi đăng nhập chỉ có bằng chứng cũ: `App/LaunchAtLogin.swift` và dòng `login.set enabled=true status=SMAppServiceStatus(rawValue: 1)` trong báo cáo nghiệm thu M2. Chi tiết ở `reports/a-day-8.md` mục 4.
- [x] Báo supervisor nhánh đã chọn, vì Phase 6 cài lại MacBook theo nhánh đó.

## Validation

- `reports/a-day-8.md` có: kết quả WidgetProbe, kết quả OSWidget, nhánh, checklist 10 đạt hay không kèm dòng log.
- Nhánh "app không mở": `bash -n` và `shellcheck` sạch; chạy script một lần cài lại được MacBook, `scripts/acceptance-menu-bar.sh 1` PASS sau đó.

## Risks

- Ngày 30 app vẫn mở nhưng hết hạn vài ngày sau: ghi ngày kiểm; Phase 13 nhắc kiểm lại trong tuần theo dõi.
- Đăng xuất làm dừng `log stream` chạy nền của session khác: báo supervisor trước khi đăng xuất.

## Rollback

Không đổi mã ở nhánh "A đạt". Nhánh "app không mở": xoá script; app cũ vẫn cài lại được bằng lệnh ở `apps/macos/README.md`.
