# Review: mục nhắc nhở cục bộ trong store

Nhánh `feat/local-reminder-items` (commit 719d594) đã được review, không cần sửa gì, và đã merge vào main bằng `--no-ff` (af2003f). Phase "Local reminder items in the store" được đánh dấu Done trong f3d25b4.

## Kết luận

Thay đổi đúng với Design của phase. Không có lỗi nào cần sửa, cũng không có điểm nào cần operator quyết định. Ba lệch so với Design mà supervisor đã chấp nhận (id dùng UUID chữ thường, `summary` bằng `text`, `updateReminderItem` không làm gì với reminder chưa fire) không gây lỗi nào.

## Các điểm đã kiểm tra

- **Dedupe trong `replaceAll`** (`Store/ItemStore.swift:143`): `seen.insert` không phải mới. Main đã lọc id trùng của server như vậy từ commit 431198d, và `StoreApplyTests` vẫn kiểm điều đó. Nhánh chỉ thêm `!$0.isLocal` vào bộ lọc và nối các hàng local vào sau, nên danh sách server thật không đổi hành vi. Giữ nguyên.
- **Thứ tự hàng local sau `replaceAll`**: hàng local nằm sau các mục server trong `items`, nhưng list (`visibleItems`, `ItemStore.swift:70-73`) và widget (`WidgetSnapshot.make`, `Widget/WidgetSnapshot.swift:50`) đều sắp lại theo `newestFirst`, nên hàng vừa fire vẫn lên đầu. `reapplyQueue` (`:306`) không bao giờ chạm vào hàng local, vì không có id local nào vào được `queue`.
- **Short-circuit của `enqueue`** (`:274`): read, unread và delete trên hàng local đổi `items` trực tiếp, lưu file và return trước khi chạm `queue`. Guard ở `:272` làm hàng local đã xoá bỏ qua mọi thao tác cho tới lần fire sau, đúng như phase yêu cầu. `queue.append` (`:289`) là chỗ duy nhất thêm vào `queue`; `drain` (`:237`) đi qua `enqueue`. `SyncEngine` chỉ gửi `store.queue` (`Sync/SyncEngine.swift:254`), còn `Triggers` chỉ theo dõi `queue`. Widget chỉ ghi `WidgetAction` vào inbox (`Widget/ItemIntents.swift:58`). Không còn đường nào đưa id local tới Worker.
- **`fireReminder` trên hàng đang có trạng thái** (`:163`): hàng được thay toàn bộ bằng một hàng mới với `readAt` và `deletedAt` bằng nil, `createdAt` là lúc fire, vẫn chỉ một hàng, và serial của announcement tăng. Các test `secondFireReplacesTheRowAsNewestUnreadWithANewSerial` và `afterDeleteANewFireBringsTheRowBackUnread` kiểm điều này.
- **Đọc lại từ `store.json` và `StoreReader`**: test `rowSurvivesReloadAndTheWidgetReaderSeesIt` kiểm cả hai.
- **`PopupPolicy` với `popupKey`** (`Popup/PopupPolicy.swift:83`): tắt `notification` vẫn hiện reminder; tắt `reminder` thì chặn reminder với lý do `kind` và vẫn hiện mục server. Các test `PopupPolicyTests` cũ vẫn qua.

## Mutation

Mỗi mutation đều làm test fail, và mã đã được khôi phục sau đó (`git status` sạch):

| Mutation | Test fail |
|---|---|
| Đưa bộ lọc `replaceAll` về như main | `fullSyncKeepsLocalRowsAndDropsServerOnes`, `serverListCannotReplaceALocalRow` |
| Tắt short-circuit trong `enqueue` | `readUnreadAndDeleteApplyDirectlyWithoutQueueing`, `widgetActionsOnALocalRowChangeItAndLeaveTheQueueEmpty` |
| `PopupPolicy` dùng lại `item.kind` | `reminderPopupIgnoresTheNotificationToggle`, `reminderToggleSilencesOnlyReminders` |

## Kiểm tra

- `swift test` trên main sau merge: 393 test trong 37 suite đều qua.
- Trên nhánh, lần chạy đầu báo 3 issue khi load average của máy khoảng 41. Bốn lần chạy toàn bộ sau đó đều qua. Lần đầu không lưu tên test fail, nên không xác định được đó có phải `VocabTests audioThatDoesNotStartInTimeIsSpoken` (đã biết là fail khi máy tải nặng) hay không.
- `xcodegen generate` cùng `xcodebuild` Debug: BUILD SUCCEEDED. Derived data đã xoá.
- Commit message, comment trong mã và tên test không chứa ID của plan, phase hay quyết định nào.

## Ghi chú, không chặn merge

- `StatusMenu` (`App/MenuBar/StatusMenu.swift:31`) vẫn liệt kê theo `kind`, nên chưa có mục "Nhắc nhở". Phase 3 đã có kế hoạch cho việc này (`StatusMenu.kinds(in:)` dùng `popupKey`).
- `popupKey` là `"reminder"`. Nếu sau này server thêm một `kind` tên là `reminder`, hai loại sẽ dùng chung toggle. Hiện tại server không có kind nào như vậy.
