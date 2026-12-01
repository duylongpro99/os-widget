# Debug: widget What's up cỡ lớn trống trên desktop

Ngày 2026-12-01, main ở 853336f, bản Release của 040a1ef đang chạy. Chỉ chẩn đoán, không sửa mã sản phẩm.

## Kết luận

Lỗi nằm ở **view cỡ lớn của widget**, không phải ở instance cũ. Renderer của hệ thống (NotificationCenter) tính ra
toạ độ NaN cho các phần tử bấm được của view lớn, nên cả cây layout sụp: không vẽ gì, kể cả nền Aurora.

- **Gỡ rồi thêm lại không đổi gì.** Instance lớn mới, thêm từ bản hiện tại vào đúng chỗ cũ (974,41, 360×360), vẫn trống.
  Bản xem trước cỡ lớn trong thư viện widget cũng trống. Bản xem trước này dùng `ItemsSamples`, không đọc store. Trong
  khi đó bản xem trước nhỏ và vừa vẽ đúng.
- **NotificationCenter crash vì NaN.** Lúc 09:47:52.940 NotificationCenter tạo phiên render cho instance
  `OSWidgetItems:systemLarge` mới (lúc thả widget đang kéo từ thư viện) và render LIVE lúc .955. Lúc 09:47:53.06 nó
  trap `Invalid view geometry: x is NaN`. Stack đi qua `NSWindow recalculateKeyViewLoop` →
  `FocusBridge.updateDefaultKeyViewLoop` → `KeyViewProxyCache.layoutProxy` → `NSView setFrame:`
  (`~/Library/Logs/DiagnosticReports/NotificationCenter-2026-12-01-094756.ips`). Proxy này được tạo cho các phần tử bấm
  được (`Button`, `Link`). Hệ thống tự mở lại NotificationCenter.
- **Nguồn NaN nằm trong `ItemRow`, phần chỉ cỡ lớn mới có.** Medium dùng cùng header, hero, `HeroButtons` và
  `Text(ageSince:)` mà vẽ đúng. Cỡ lớn chỉ thêm 4 hàng `ItemRow` (`apps/macos/Widget/ItemsWidgetView.swift:98-105`).
  Điểm nghi số 1 là `apps/macos/Widget/ItemRow.swift:21-29`: `HStack { kind · Text(ageSince:) }.fixedSize()`.
  `.fixedSize()` hỏi kích thước lý tưởng (đề xuất nil) của chữ ngày giờ tự cập nhật
  (`Text(.currentDate, format: .offset…)`, `OSWidgetKit/Widget/WidgetAge.swift:16`). Medium dùng cùng loại chữ này
  nhưng trong khung có độ rộng hữu hạn, không có `fixedSize`. Chưa chứng minh được bằng bisect (xem "Chưa chứng minh").

## Các giả thuyết

| Giả thuyết | Kết quả | Bằng chứng |
|---|---|---|
| Instance hoặc cấu hình cũ từ bản trước redesign | **Sai** | Thêm lại instance mới thì vẫn trống (`large-readded`), xem trước trong thư viện cũng trống. Log chỉ có một kind `OSWidgetItems`, `intentHash: 0`, giống medium. `pluginkit` chỉ có một `local.oswidget.app.widget`. Extension pid 67713 chạy đúng inode 265265586 của file đã cài. Tên cửa sổ "OS Widget" chỉ là tiêu đề NotificationCenter giữ từ trước: sau Edit Widgets, **cả hai** cửa sổ (kể cả medium vẫn vẽ đúng) đổi thành "What's up". |
| Timeline hoặc archive không mã hoá được | Sai | `chronod`: `OSWidgetItems:systemLarge … reload: succeeded with 5 entries` lúc 09:40:34. NotificationCenter: `Content load successful … systemLarge` và `Evaluated inner view with result: LIVE`. Không có lỗi archive nào cho large mà medium không có. Ba dòng `bundleStubNotSupported` lúc 21:39 tối qua là lúc cài lại, xảy ra cho cả hai cỡ. |
| View lớn vượt giới hạn của WidgetKit hoặc layout NaN trong renderer hệ thống | **Đúng** | Crash NaN ở trên. Ảnh `-l` của cửa sổ lớn lúc desktop được focus chỉ có nền xám mặc định của hệ thống, không có nền Aurora, nên `containerBackground` cũng không được vẽ: view không layout được. Hôm qua AX có đủ 15 nút nhưng mọi phần tử rộng 0. Hôm nay sau khi thêm lại, nhóm widget 344×344 không có phần tử con nào. 15 nút khớp với hero (4 nút) cộng 4 link hàng, 4 🗑 và 3 ✓ (nếu một hàng đã đọc), nên đó là cây của view Aurora lớn. |
| Render offscreen khác renderer hệ thống | **Đúng, giải thích vì sao trước đây không thấy lỗi** | Harness offscreen của phiên self-check thay `SwiftUI.Link` bằng một stub chỉ vẽ label (`LinkStub.swift`), vì `ImageRenderer` không vẽ được `Link`. Nó cũng không có bước key view loop. Harness mới của phiên này host view thật (`Link` thật) trong `NSHostingView` 344×344 rồi `recalculateKeyViewLoop()`: 29 view, 0 frame NaN. `Text(ageSince:).fixedSize()` cho `fittingSize` 60×16. Nghĩa là SwiftUI chạy trực tiếp không tái hiện lỗi. NaN chỉ có trong renderer dựng lại view từ archive của NotificationCenter. Chế độ màu, locale hay dynamic type không phải nguyên nhân: lỗi có cả ở sáng lẫn tối, mờ lẫn đầy đủ màu. |
| "Tapped widget was not flagged as visible" | Không liên quan | Medium cũng ghi đúng dòng này lúc 09:38:05 và 09:38:17 mà vẫn mở app bình thường. |

## Gỡ và thêm lại

Đã làm bằng cú bấm thật: chuột phải lên widget lớn → Remove Widget → chuột phải lên medium → Edit Widgets… → tìm
"What" → bấm bản xem trước cỡ lớn → kéo tới (974,41) → Done.

Lần kéo đầu tiên thẳng từ thư viện làm NotificationCenter crash như trên. Lần thứ hai thì thêm được. Instance mới vẫn
trống. Kết quả cuối: một medium (614,41) và một large (974,41) như ban đầu, không còn widget nào khác.

Vì instance cũ không phải nguyên nhân, `docs/setup-guide.md` **không** cần thêm câu về việc gỡ và thêm lại widget.

## Đề xuất sửa (tối thiểu)

Sửa `apps/macos/Widget/ItemRow.swift:21-29`. Bỏ `.fixedSize()` của HStack kind · tuổi, thay bằng `.layoutPriority(1)`.
`lineLimit(1)` vẫn giữ một dòng, và tiêu đề co lại trước. Như vậy không còn phép đo kích thước lý tưởng nào trên chữ
ngày giờ tự cập nhật.

Nếu bản này vẫn trống, thử tiếp theo thứ tự sau, mỗi lần một thay đổi:

1. Trong hàng, thay `Text(ageSince:)` bằng chữ tĩnh tính theo `entry.date`.
2. Bỏ `.frame(maxWidth: .infinity)` của tiêu đề trong label của `Link` (`ItemRow.swift:20`), đặt `Spacer` ngoài `Link`.

Phiên sửa phải cài bản Release theo `docs/setup-guide.md` mục 1 để kiểm, vì lỗi chỉ hiện trong renderer hệ thống.

## Kiểm tra fail hôm nay, pass sau khi sửa

Không có test offline nào tái hiện được lỗi: cả `ImageRenderer` lẫn `NSHostingView` đều layout đúng. Kiểm tra phải
chạy trên bản đã cài. Nên thêm vào phần large của `scripts/acceptance-widget.sh`:

- Tìm cửa sổ NotificationCenter 360×360 của What's up (`CGWindowListCopyWindowInfo`, owner "Notification Center").
- Đọc cây AX của cửa sổ đó (`AXUIElementCreateApplication(pid NotificationCenter)` → `AXWindows` → children).
- **FAIL** nếu không có `AXStaticText` "What's up" hay `AXButton` nào có chiều rộng > 0.
- Kiểm phụ: `log show --predicate 'process == "NotificationCenter"'` không có `x is NaN`, và không có
  `NotificationCenter-*.ips` mới trong `~/Library/Logs/DiagnosticReports`.

Hôm nay kiểm tra này FAIL: cửa sổ (974,41 360×360) chỉ có `AXGroup` 344×344, không có phần tử con. Sau khi sửa, nó
phải liệt kê "What's up", "N mới" và các nút với độ rộng thật, như medium hiện nay ("Đã đọc" 63×25, "Xem chi tiết"
92×25).

## Phần nghiệm thu widget lớn

Không chạy được. Cả bốn bước đều cần widget lớn vẽ ra: chạm hàng, chạm ✓, phần large của `acceptance-widget.sh 2`,
`read` và `checklist`. Widget lớn sau khi thêm lại vẫn trống, nên chúng vẫn bị chặn bởi lỗi này và phải chạy lại sau
khi sửa.

## Chưa chứng minh

Dòng gây NaN chưa được chứng minh bằng bisect. Muốn bisect phải cài các biến thể của widget vào hệ thống, mà brief cấm
đụng app đã cài và đăng ký pluginkit. Bằng chứng hiện có chứng minh lỗi nằm ở view lớn trong renderer hệ thống, và chỉ
`ItemRow` khác medium. `.fixedSize()` quanh chữ ngày giờ tự cập nhật là cấu trúc duy nhất trong hàng đòi kích thước lý
tưởng. Phiên sửa xác nhận bằng kiểm tra AX ở trên sau mỗi lần cài.

## Dọn dẹp

- Các app đã ẩn để chụp desktop đã hiện lại, MSTeams lại ở trên cùng như lúc đầu.
- Vẫn một `OSWidget` (92246) và một `OSWidgetWidget` (67713).
- Harness, công cụ AX và ảnh nằm trong scratchpad của phiên, ngoài repo:
  `/private/tmp/claude-501/-Users-onedayin20902-personal-os-widget/ef1d8aeb-8acd-4b10-9ae8-61fdda7d9e8b/scratchpad/`
  (`ev/`, `host/`, `large-check.sh`).
- Không đụng mã, docs, script, app đã cài, pluginkit, Keychain, App Group hay server. Không tạo mục thử nào.
- NotificationCenter crash một lần do lần kéo đầu tiên. Hệ thống đã tự mở lại nó, và hai widget What's up ở đúng chỗ.

## Câu hỏi chưa giải quyết

- Có cho phiên sửa cài lần lượt các biến thể để bisect không? Đây là cách duy nhất để chứng minh dòng gây lỗi.
