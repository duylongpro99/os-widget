# Review: sửa hai lỗi popup nhắc nhở

Nhánh `fix/reminder-popup-once` (24c2e50, 87e9f93, d5d5cf5 trên 505a993) đã được review và merge `--no-ff` vào main ở `1dfcaea`. Không có finding nào cần sửa; không có commit sửa. Worktree và nhánh đã xoá.

## Kết luận từng điểm kiểm

- **`fireReminders` gom một lần lưu, một announcement** (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Store/ItemStore.swift:174-201`): đạt. Hàm nội bộ `fire` upsert mọi hàng, gọi `save()` một lần và `announce(rows)` một lần; `announce` sắp newest-first (`ItemStore.swift:151-157`, so `createdAt` rồi `id`). Danh sách rỗng trả về sớm ở `:179`, và `announce` cũng bỏ qua danh sách rỗng, nên serial không tăng. Hàng được dựng mới hoàn toàn (không có `readAt`, `deletedAt`), nên hàng đã đọc hoặc đã xoá quay lại chưa đọc. `fireReminder(id:title:text:)` (`:167-169`) đi qua cùng đường, test cũ `secondFireReplacesTheRowAsNewestUnreadWithANewSerial` vẫn đạt.
- **Runner gom theo tick** (`apps/macos/App/Reminders/ReminderRunner.swift:181-189`): đạt. `scheduler.tick` trả về nhắc nhở theo khoảng và theo giờ trong cùng một mảng (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Reminders/ReminderScheduler.swift:74-78`), nên hai loại đến hạn cùng lúc vào một announcement. Trước khi ngủ, `pause` chỉ trả về nhắc nhở theo giờ (`ReminderScheduler.swift:86-91`), một lô. Khi thức, `resume` rồi `checkDaily` gọi `fire` hai lần trong cùng một lượt (`ReminderRunner.swift:97-100`), nhưng `dailyDue` đặt `lastDailyCheck = now` nên lần thứ hai trả rỗng và `fireReminders([])` không làm gì: phần bắt kịp vẫn là một announcement.
- **`summary: ""`**: đạt. Mọi chỗ đọc `summary` đều có điều kiện `isEmpty`: `CardSummary` (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/Cards/CardView.swift:94`), `ItemDetailContent` (`Cards/ItemDetailContent.swift:24`), `CompactCardView.detail` (`Cards/Compact/CompactCardView.swift:59-60`). Hàng thu gọn của list (`apps/macos/App/MenuBar/CollapsedItemRow.swift`) và hàng phụ của widget (`apps/macos/Widget/ItemRow.swift:16`) chỉ dùng tiêu đề. Không có tìm kiếm hay accessibility label nào đọc `summary`. `Item` mã hoá và giải mã chuỗi rỗng bình thường. Mục server không đổi. `updateReminderItem` lưu cùng hình dạng (`ItemStore.swift:209-210`).
- **Hàng lưu theo hình dạng cũ** (summary bằng text): popup, thẻ mở rộng và cửa sổ chi tiết vẫn hiện text hai lần (một dòng xám có ký hiệu markdown thô, rồi text đã diễn giải) cho đến lần nổ hoặc lần sửa kế tiếp; widget chỉ hiện một lần. Chấp nhận được: nhắc nhở theo khoảng nổ lại sau tối đa N phút dùng máy, nhắc nhở theo giờ ở lần kế tiếp, và lần nổ đó ghi đè hàng theo hình dạng mới. Không cần migration.

## Mutation

Mỗi lần đổi một chỗ trong `ItemStore.swift`, chạy `swift test --filter LocalReminderItemTests`, rồi khôi phục:

- Announce từng hàng trong lô: `remindersFiredTogetherMakeOneAnnouncement` hỏng 3 kỳ vọng (serial, tập id, `othersCount == 1`).
- Bỏ hai guard danh sách rỗng: `firingNoRemindersAnnouncesNothing` hỏng (`announcement == nil`).
- `updateReminderItem` ghi lại `summary = text`: `editedTextIsStoredOnceInTheBody` hỏng (`row.summary.isEmpty`).

## Render offscreen

Harness SwiftPM ở scratch, dùng chính `PopupContentView`, `CollapsedItemRow`, `CardView`, `ItemDetailContent`, `CompactCardView`; đã xem từng ảnh rồi xoá harness.

- Popup có text: tiêu đề, text một lần (đậm đúng), footer. Không text: tiêu đề rồi footer. Hai nhắc nhở cùng lô: serial tăng một, 2 mục, popup hiện một cái và "+1 mục khác".
- Mục server: dòng summary xám rồi text, như trước. Hàng hình dạng cũ: text hai lần như mô tả ở trên.
- Hàng list thu gọn: tiêu đề và dòng nguồn · loại · tuổi. Nội dung chi tiết: text một lần; không text thì trống.
- Thẻ compact của widget: tiêu đề và một dòng text (markdown thô, hành vi có sẵn); không text chỉ tiêu đề.

## Kiểm tra trên main sau merge

- `heavy-run.sh -c 'cd apps/macos/OSWidgetKit && swift test'`: 469 test trong 43 suite đạt. Không có test chập chờn.
- Release build (`xcodegen generate` rồi `xcodebuild ... -configuration Release`): BUILD SUCCEEDED, không có hộp thoại keychain. Đã gỡ đăng ký pluginkit và LaunchServices của bản build và xoá derived data; `pluginkit -m` còn đúng một plug-in, bản trong `/Applications`.
- Commit message, comment và tên test không chứa mã plan, phase hay quyết định.

## Ghi chú, để sau

- Khi hai nhắc nhở cùng lô có cùng `createdAt`, cái hiện trong popup và đứng trên trong list được chọn theo `id` (UUID), tức là tuỳ ý nhưng ổn định. Không phải lỗi.
- `PopupController.observeAnnouncements` (`apps/macos/App/Popup/PopupController.swift:61-68`) vẫn chỉ thấy announcement cuối nếu hai announcement từ hai nguồn khác nhau (một vòng sync và một lần nổ nhắc nhở) rơi vào cùng một lượt trước khi `Task` của `onChange` chạy. Bản sửa này loại trường hợp của nhắc nhở; trường hợp trộn nguồn là có sẵn, hiếm, nên để follow-up.
- Widget in markdown thô và khoảng đệm của thẻ không nội dung: giữ nguyên theo quyết định của supervisor.

## Cần kiểm lại trên bản cài

Hai nhắc nhở cùng một tick cho một popup với `others=1` trong dòng `popup.shown`; popup, list, cửa sổ chi tiết và widget hiện text một lần sau lần nổ đầu tiên của bản mới; nhắc nhở không text chỉ hiện tiêu đề.
