# Sửa hai lỗi popup nhắc nhở

Nhánh `fix/reminder-popup-once`, worktree `/Users/onedayin20902/personal/os-widget-reminder-popup-once`, tách từ main `505a993`. Chưa merge, chưa push.

## Kết quả

- Lỗi 1 (hai nhắc nhở cùng tick chỉ hiện popup của cái sau, `others=0`): đã sửa ở commit `24c2e50`. Các nhắc nhở đến hạn trong một tick giờ vào store thành một announcement, như một vòng sync; popup hiện một cái và đếm cái kia là "+1 mục khác".
- Lỗi 2 (text của nhắc nhở in hai lần): đã sửa ở commit `87e9f93`. Hàng nhắc nhở giữ text trong `body.text`, `summary` để rỗng; mỗi bề mặt hiện text đúng một lần, nhắc nhở không có text chỉ hiện tiêu đề.
- Mục từ server không đổi: không đụng view nào, không đổi đường đi của sync.

## Nguyên nhân đã chứng minh

### Lỗi 1

- `apps/macos/App/Reminders/ReminderRunner.swift:180-186` (trước khi sửa): `fire(_:)` gọi `store.fireReminder` cho từng nhắc nhở, và `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift:180` (trước khi sửa) gọi `announce([row])` mỗi lần, nên hai nhắc nhở cùng tick tạo hai announcement liên tiếp trong cùng một vòng run loop.
- `apps/macos/App/Popup/PopupController.swift:61-68`: `observeAnnouncements` dùng `withObservationTracking`; `onChange` chỉ báo lần thay đổi đầu rồi đọc lại trong một `Task` sau đó, lúc ấy `announcement` đã là cái thứ hai (serial 2, chỉ chứa nhắc nhở sau). Cái thứ nhất không bao giờ được `handle`, nên `PopupPolicy.merge` không có gì để gộp và log ghi `others=0`.
- Test chứng minh: `remindersFiredTogetherMakeOneAnnouncement` chạy qua đường cũ (hai lần `fireReminder`) cho `serial == 2` và announcement chỉ có một mục, `othersCount == 0` (3 kỳ vọng hỏng). Với API mới, test trước khi sửa không biên dịch được (`ItemStore` chưa có `fireReminders`).

### Lỗi 2

- `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift:170-171` và `:189-190` (trước khi sửa): `fireReminder` và `updateReminderItem` ghi cùng một text vào cả `summary` lẫn `body.text`.
- Các view vẽ cả hai: thẻ popup `Cards/NotificationCardView.swift:16-21` (`CardSummary` rồi text), nội dung chi tiết `Cards/ItemDetailContent.swift:24-33` (dùng cho thẻ mở rộng trong list và cửa sổ chi tiết). Widget dùng `CompactCardView.detail` (`Cards/Compact/CompactCardView.swift:43-61`): dòng đầu của text, nếu không có thì summary, nên widget vốn chỉ hiện một lần. Hàng thu gọn trong list (`App/MenuBar/CollapsedItemRow.swift`) và hàng phụ của widget (`Widget/ItemRow.swift`) chỉ có tiêu đề.
- Test chứng minh: `firedTextIsStoredOnceInTheBody` và `editedTextIsStoredOnceInTheBody` hỏng trước khi sửa ở `row.summary.isEmpty`.

## Cách sửa

- Lỗi 1: thêm `ItemStore.fireReminders(_ reminders: [Reminder])`, upsert mọi hàng, lưu một lần và gọi `announce` một lần cho tất cả; danh sách rỗng không làm gì. `fireReminder(id:title:text:)` giữ nguyên và đi qua cùng hàm nội bộ. `ReminderRunner.fire` gom các nhắc nhở còn bật rồi gọi `fireReminders` một lần; dòng log `reminder.fired` vẫn một dòng cho mỗi nhắc nhở.
- Lỗi 2: hình dạng lưu được chọn là `summary = ""`, `body = {"text": text}` (không có body khi text rỗng). Lý do: text của nhắc nhở là markdown (`Reminder.text`), còn `body.text` là chỗ các thẻ vẽ markdown, cho tối đa 8 dòng trong popup và màu chữ chính trong chi tiết; `summary` chỉ là dòng phụ màu xám, 3 dòng, không markdown. Không cần sửa view nào, nên không có trường hợp riêng cho hàng local.

## Test

- Thêm 5 test trong `LocalReminderItemTests`: `remindersFiredTogetherMakeOneAnnouncement`, `firingNoRemindersAnnouncesNothing`, `firedTextIsStoredOnceInTheBody`, `emptyTextLeavesOnlyTheTitle`, `editedTextIsStoredOnceInTheBody`. Không test cũ nào bị sửa (không test cũ nào kiểm `summary` của hàng nhắc nhở).
- Fail trước khi sửa: 3 test hỏng như mô tả ở trên; `emptyTextLeavesOnlyTheTitle` và `firingNoRemindersAnnouncesNothing` là test giữ hành vi.
- `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'`: 469 test trong 43 suite đều đạt (trước là 464). Không có test chập chờn.
- `heavy-run.sh -c 'cd apps/macos && xcodegen generate && xcodebuild ... -configuration Debug ... build'`: BUILD SUCCEEDED, không có hộp thoại keychain. Đã gỡ đăng ký LaunchServices và pluginkit của bản build rồi xoá derived data; `pluginkit -m` còn đúng một plug-in, bản trong `/Applications`.

## Render offscreen

Harness SwiftPM ở scratch (ngoài repo) dùng chính các file view của app và widget, vẽ bằng `NSHostingView` trong cửa sổ không hiện. Đã xem từng ảnh:

- Popup có text: tiêu đề "Nhìn xa 6 m", text một lần (markdown đậm đúng), footer. Không còn dòng xám lặp.
- Popup không text: tiêu đề rồi footer, không có khoảng trống.
- Popup hai nhắc nhở cùng lúc: announcement serial 1 có 2 mục; popup hiện một cái kèm "+1 mục khác".
- Mục server (summary + text): như trước, dòng summary xám rồi text.
- List thu gọn: chỉ tiêu đề và dòng nguồn · loại · tuổi. List mở rộng: text một lần dưới band; khi không có text, band rồi các nút, chỉ còn khoảng đệm chuẩn 16 pt của thẻ (giống mọi mục không có nội dung, không đổi so với trước).
- Cửa sổ chi tiết: text một lần; không text thì band rồi nút, khoảng đệm chuẩn của cửa sổ.
- Widget nhỏ: số chưa đọc và tiêu đề. Vừa và lớn: tiêu đề và một dòng text; không text thì chỉ tiêu đề; hàng phụ ở widget lớn chỉ tiêu đề.

## Hạn chế và cần kiểm lại trên máy

- Hàng nhắc nhở đã lưu trong `store.json` của bản đang cài vẫn có `summary` cũ cho đến lần nổ hoặc lần sửa tiếp theo, lúc đó được ghi lại theo hình dạng mới.
- Widget in markdown nguyên văn (ví dụ `**20 giây**`), vì `CompactCardView.detail` cố ý không diễn giải markdown; đây là hành vi có sẵn, áp dụng cho cả mục server, nằm ngoài phạm vi.
- Trên bản cài cần kiểm lại: hai nhắc nhở cùng một tick cho một popup với `others=1` trong dòng `popup.shown`; popup, list, cửa sổ chi tiết và widget hiện text một lần; nhắc nhở không text chỉ hiện tiêu đề.
