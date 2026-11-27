---
phase: 2
title: "Popup \"+N\" chỉ đếm mục còn hiện"
status: completed
priority: P2
effort: "2h"
dependencies: []
---

# Phase 2: Popup "+N" chỉ đếm mục còn hiện

Client. MacBook, bắt đầu ngay. Chỉ sửa mã và test; kiểm trên app thật ở Phase 6.

## Goal

Nút "+N mục khác" trên popup đếm đúng số mục khác còn chưa đọc và còn hiện, không cộng dồn và không đếm mục đã xoá (mở từ M2, [follow-ups](../261123-2105-m2-menu-bar-app-supervisor/follow-ups.md): "+N cộng dồn và đếm mục đã xoá (PopupPolicy.merge): để làm sau, cần đổi hợp đồng PopupPolicy/PopupController (giữ tập id đang hiện)").

## Context

- `Popup/PopupPolicy.swift`: `PopupDecision.show(newest:othersCount:)`; `merge(current:incoming:)` cộng `currentOthers + 1 + incomingOthers`, nên mục tới lại hay mục đã xoá vẫn được đếm.
- `App/Popup/PopupController.swift` gọi `merge` (dòng 78) và ghi `popup.shown … others=…`; `App/Popup/PopupContentView.swift` hiện "+\(othersCount) mục khác".
- FR-8: nhiều mục tới cùng lúc mở một popup hiện mục mới nhất kèm số mục còn lại.

## Requirements

1. `PopupDecision.show` mang tập id khác (`others: [Item.ID]` hoặc `Set`) thay cho số; `othersCount` tính từ tập.
2. `merge` hợp tập của popup hiện tại (cả mục đang hiện) với tập mới, bỏ mục mới nhất, không trùng.
3. Trước khi hiện hoặc cập nhật số, `PopupController` bỏ khỏi tập các mục đã đọc, đã xoá hoặc hết hạn theo kho (`ItemStore.visibleItems` chưa đọc). Kho đổi trong lúc popup mở (xoá ở máy kia, xoá ở widget) thì số cập nhật; về 0 thì ẩn nút.
4. Mục đang hiện bị xoá ở nơi khác: popup đóng với lý do mới `popup.closed reason=removed` (không thay bằng mục khác, giữ hành vi đơn giản).
5. Dòng log `popup.shown` giữ định dạng `others=<n>`.

## Files

- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Popup/PopupPolicy.swift`
- Modify: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/PopupPolicyTests.swift`
- Modify: `apps/macos/App/Popup/PopupController.swift`, `apps/macos/App/Popup/PopupContentView.swift`

## Steps

- [ ] Đổi `PopupDecision` sang tập id; sửa `decide` và `merge`.
- [ ] Hàm thuần `PopupPolicy.prune(_ decision:, visibleUnread: Set<Item.ID>)` và test.
- [ ] `PopupController` theo dõi kho (cùng cách app đang quan sát `ItemStore`) để cắt tập khi kho đổi.
- [ ] Test: hai lần merge cùng một mục không tăng số; mục đã xoá không được đếm; xoá hết mục khác thì số về 0; mục đang hiện bị xoá thì quyết định đóng.

## Validation

- `swift test` pass; build compile-only như Phase 1.
- `git grep -n "currentOthers + 1" apps/macos` không còn kết quả.
- Kiểm trên app thật ở Phase 6: publish 3 mục, xoá một mục trong danh sách khi popup mở, nút thành "+1".

## Risks

- Đổi kiểu `PopupDecision` chạm test cũ của M2: sửa test theo hợp đồng mới, không xoá kiểm FR-8.
- Phase 1 và Phase 2 cùng ở `apps/macos` nhưng không chung file; cook đến sau rebase.

## Rollback

Revert commit; "+N" quay về đếm cộng dồn.
