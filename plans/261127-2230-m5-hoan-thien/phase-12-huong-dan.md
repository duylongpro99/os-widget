---
phase: 12
title: "Hướng dẫn cài đặt, token và loại mới"
status: pending
priority: P2
effort: "3h"
dependencies: [1, 7, 8, 9]
---

# Phase 12: Hướng dẫn cài đặt, token và loại mới

Tài liệu. Mở khi Phase 1, 7, 8 và 9 xong, để hướng dẫn ghi đúng cách đã làm thật.

## Goal

Một hướng dẫn trong `docs/` đủ để cài lại app trên một Mac mới, cấu hình token cho app và cho một bên gửi mới, và thêm một loại nội dung mới (roadmap Giai đoạn 5, gạch 5).

## Context

- Nguồn: `apps/macos/README.md` (build, widget, cấu hình), architecture §3.3 (ba việc khi thêm `kind`), §4.1 (hai token, mã lỗi), §4.2 (CLI, biến môi trường), §6, §9; báo cáo Phase 5, 6, 7, 8, 9.
- Docs viết tiếng Việt, câu đầy đủ, như các file hiện có trong `docs/`.

## Requirements

1. `docs/setup-guide.md` gồm:
   - **Cài app trên một Mac**: yêu cầu (macOS, Xcode, xcodegen, Apple ID cho Team ID), lệnh build và cài theo nhánh đã chọn ở Phase 5 (và chu kỳ build lại nếu nhánh "app không mở"), thêm widget, gỡ widget trùng từ derived data, chạy khi đăng nhập.
   - **Token**: hai token và quyền của chúng (architecture §4.1); token client nhập ở Cài đặt và nằm trong Keychain; token publish cho CLI lấy từ Keychain vào biến môi trường; token publish cho bên gửi đặt ở secret của nơi chạy (GitHub Actions, `~/.hermes/.env`); đổi token (đặt secret mới ở Worker, cập nhật mọi nơi, app hết cảnh báo ở vòng sau). Không ghi giá trị nào.
   - **App báo gì khi lỗi**: bảng trạng thái của Phase 1 và cách xử lý từng trạng thái.
   - **Thêm một bên gửi**: chọn `source`, tiền tố `dedupe_key`, `priority`, `ttl`; ví dụ CLI và `curl`; ví dụ thật của blog và Hermes (trỏ tới cách nối, không chép cấu hình).
   - **Thêm một loại nội dung mới**: ba việc của architecture §3.3 với tên file thật (biến thể trong crate `envelope`, kiểu và view trong `OSWidgetKit/Sources/OSWidgetKit/Model/` và `Cards/`, bố cục rút gọn ở `Cards/Compact/`), test cần thêm, và việc deploy Worker; loại lạ vẫn hiện `title` và `summary` khi app chưa cập nhật.
2. `apps/macos/README.md` trỏ sang hướng dẫn cho phần cài trên máy mới; không lặp nội dung.
3. Architecture §3.3 thêm một câu trỏ sang hướng dẫn; §9 ghi chu kỳ build lại nếu nhánh "app không mở".

## Files

- Create: `docs/setup-guide.md`
- Modify: `apps/macos/README.md`, `docs/architecture.md` (§3.3, §9)

## Steps

- [ ] Viết theo báo cáo thật, không theo trí nhớ; mỗi lệnh đã chạy ở Phase 5 đến 9.
- [ ] Kiểm mọi đường dẫn và tên kiểu được nhắc tới bằng `git grep` hoặc `ls`.
- [ ] Đọc lại như một người cài Mac thứ ba: thiếu bước nào thì thêm.

## Validation

- Mọi liên kết tương đối trong `docs/setup-guide.md` mở được; mọi đường dẫn tồn tại.
- `git grep -nE 'sb_secret_|sb_publishable_[A-Za-z0-9]{8,}|Bearer [A-Za-z0-9]{16,}' docs apps/macos/README.md` rỗng.
- Dưới 800 dòng (docs.maxLoc).

## Risks

- Hướng dẫn lệch khi nhánh ký đổi sau này: một chỗ duy nhất cho lệnh cài, các file khác trỏ tới đó.

## Rollback

Revert commit.
