# Review: danh sách mục với mục mới nhất mở rộng

Kết luận: đạt, đã merge vào main. Một lỗi nhỏ đã sửa trên nhánh trước khi merge; không có điểm nào cần người vận hành quyết định.

## Phạm vi
`git diff main...feat/expanded-item-list` (c07500d, 2665ebe, 4463949, gốc be4b407): `ListExpansion` và test, `ItemDetailContent`, `ExpandedItemCard`, `CollapsedItemRow`, `ItemListView`/`ItemListModel`, `MenuBarController`.

## Phát hiện
1. Đã sửa (0ff5e2a): `MenuBarController.showList(focus:)` (apps/macos/App/MenuBar/MenuBarController.swift:115) gọi `store.markRead` mà không kiểm tra `isRead`, khác mọi chỗ khác trong danh sách. Focus một dòng đang thu gọn nhưng đã đọc sẽ xếp thêm một hành động đọc thừa vào hàng đợi (thêm một lần gửi lên server). Đã thêm điều kiện `store.item(id:)?.isRead == false`. App target không có test target nên sửa này không có test; logic quyết định (`Change.marksRead`) vẫn được test trong `ListExpansionTests`.

## Đã kiểm, không có lỗi
- `ListExpansion`: mục đầu luôn mở theo vị trí, bật/tắt các mục khác, `reconcile` bỏ id biến mất, `focus` trả `.none` cho mục mới nhất và mục đã mở, chỉ `.expanded` đòi đánh dấu đã đọc.
- Quy tắc đọc: mở danh sách, thu gọn và mục mới nhất mở sẵn không đánh dấu; mở rộng dòng, mở liên kết (nút footer và liên kết trong nội dung qua `OpenURLAction`), ⤢, bấm đúp, "Xem tiếp" đều đánh dấu, có kiểm `isRead` trước.
- Footer: đánh dấu đã/chưa đọc, mở liên kết, ⤢, xoá. Giới hạn 320 pt chỉ cho mục mới nhất, đo chiều cao trước khi cắt nên không dao động; mờ dần và nút "Xem tiếp".
- Bấm đúp nằm trên dải và nội dung, không gồm footer; bấm đúp trong 0,5 s sau khi mở liên kết bị bỏ qua.
- `showList(focus:)` mở, cuộn (`ScrollRequest` có serial) và nháy viền 1,6 s; id không có trong danh sách thì chỉ mở danh sách. Highlight mục mới đến vẫn như cũ. Popover rộng 410, tối đa 600 gồm header. Animator icon giữ nguyên. `popoverDidClose` gọi `listModel.clear()`. Palette và sáng/tối qua `ThemeClock` được truyền vào hosting view.
- Quyết định của supervisor (1)–(4): không thấy lỗi cụ thể. Với (3), phase 6 khi đánh dấu lúc hiện cửa sổ cần giữ kiểm `isRead` để không xếp hành động trùng, vì `ItemStore.markRead` không tự bỏ qua mục đã đọc. Với (4), 50 mục thu gọn chỉ là 50 dòng nhẹ, chỉ vài thẻ mở có đo hình học; chấp nhận được với TTL hiện tại.

## Ghi chú (không chặn)
- Khi một mục mới đến lúc danh sách đang mở, mục mới nhất trước đó tự thu gọn (đúng theo test `newerItemArrives` và theo quy tắc "mục đầu luôn mở"). Nếu người dùng đang đọc dở thì thẻ co lại; nên xem lại trong lượt kiểm tra cuối trên MacBook.
- `CollapsedItemRow` đặt `accessibilityLabel("")` cho chấm khi đã đọc; nhỏ, không sửa.

## Kiểm tra
- Mutation: bỏ điều kiện "mục mới nhất" trong `toggle` và `focus` thì 2 test thất bại (`newestStaysOpen`, `focusNewest`); đã hoàn nguyên.
- `swift test` trên nhánh: 327 test, 28 suite, đều qua. Trên main sau merge: 327, đều qua.
- Main sau merge: `xcodegen generate` và `xcodebuild` Debug (app và widget) thành công với derived data tạm, đã xoá.
- Không render offscreen thêm; cook đã render sáng/tối, thu gọn/mở và mục dài. Kiểm tra trên màn hình chuyển sang lượt cuối trên MacBook.

## Câu hỏi mở
- Không có.
