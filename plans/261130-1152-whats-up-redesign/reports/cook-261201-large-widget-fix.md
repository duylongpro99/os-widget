# Sửa widget What's up cỡ lớn trống trên desktop

Ngày 2026-12-01, nhánh `fix/large-widget-blank` từ main `1ebe4f3`, worktree
`/Users/onedayin20902/personal/os-widget-large-widget-fix`. Chưa merge vào main.

## Kết quả

Widget items cỡ lớn giờ vẽ đầy đủ trên desktop của máy này. Bisect trên hệ thống thật chứng minh nguyên nhân là
`.fixedSize()` bọc chữ tuổi tự cập nhật (`Text(ageSince:)`) trong `ItemRow`. Bản sửa đặt chữ tuổi vào khung rộng cố
định 62 pt (`apps/macos/Widget/ItemRow.swift:26-27`, hằng `ageWidth` ở dòng 43). Như vậy không còn phép đo kích
thước lý tưởng nào chạm vào chữ tuổi, mà bố cục vẫn đúng thiết kế: tuổi nằm cạnh loại, tiêu đề bị cắt, ✓ và 🗑
vẫn hiện. Chuỗi dài nhất có thể hiện là "59 seconds", đo được 61,2 pt ở cỡ chữ 11 pt; tiếng Việt ngắn hơn.

| Commit | Nội dung |
|---|---|
| `00812a0` | `fix(widget)`: khung rộng cố định cho chữ tuổi của hàng |
| `55d049d` | `test(widget)`: tiêu chí `large-draw` trong `scripts/acceptance-widget.sh` |

## Bisect

Mỗi bước: build Release, cài đúng như `docs/setup-guide.md` mục 1 (thoát app, `rm -rf`, `ditto`,
`pkill -x OSWidgetWidget`, `open`, xoá derived data), chờ `widget.timeline family=large`, chạy kiểm tra AX.

| Bước | Thay đổi | Kiểm AX | Bố cục |
|---|---|---|---|
| 0 | 040a1ef đang cài | **FAIL**: mọi phần tử có x và chiều rộng NaN, 0/16 nút rộng hơn 0, crash report `NotificationCenter-2026-12-01-094756.ips` | Trống (`before-large.png`) |
| 1 | `.fixedSize()` → `.layoutPriority(1)` | **PASS**: 16/16 nút có chiều rộng thật | Sai: tiêu đề hàng bị ép về 0, chỉ còn "Từ vựng · 1 hour" (`step1-large.png`) |
| 2 | Giữ `.fixedSize()`, đặt `Text(ageSince:)` trong `.frame(width: 62, alignment: .leading)` | **PASS** | Đúng thiết kế (`step2-large.png`) |

Bước 1 chứng minh nguyên nhân: chỉ bỏ `.fixedSize()` là widget vẽ được. Nó cũng cho thấy renderer của
NotificationCenter coi chữ tuổi tự cập nhật là chữ chiếm hết độ rộng được đề xuất. Hỏi kích thước lý tưởng (đề xuất
nil) thì ra NaN; đề xuất hữu hạn thì nó lấy hết, nên tiêu đề mất chỗ. Vì vậy bước 2 giới hạn độ rộng ngay trên chữ
tuổi. Không cần thử các điểm nghi tiếp theo (`.frame(maxWidth: .infinity)` của tiêu đề, `ItemRowActions`).

## Kiểm tra AX

Bản trong scratchpad của phiên (`large-check.sh` và `ax-large`) FAIL trên 040a1ef và PASS trên bản sửa. Tiêu chí
`scripts/acceptance-widget.sh large-draw [SINCE]` dùng cùng logic. Nó dịch một trình đọc AX nhỏ bằng `swiftc`, tìm
cửa sổ 360×360 của What's up trong NotificationCenter và FAIL khi:

- không có chữ "What's up" nào có chiều rộng hữu hạn lớn hơn 0;
- không có nút nào rộng hơn 0;
- NotificationCenter ghi `x is NaN` từ lúc cài (mặc định là thời điểm tạo `/Applications/OSWidget.app`);
- có `NotificationCenter-*.ips` mới từ lúc cài.

Tiêu chí này không cần token, không gọi server và không hỏi gì; `all` cũng chạy nó. Đã chạy `bash -n`. Trên bản
sửa nó trả mã 0. Với mốc 09:40 nó FAIL và nêu đúng crash report lúc 09:47. Sau lần cài cuối (09:59:57) không có
crash report NotificationCenter nào mới.

## Ảnh

Ảnh nằm trong scratchpad của phiên, ngoài repo, không commit:
`/private/tmp/claude-501/-Users-onedayin20902-personal-os-widget/a8123719-0bc4-44e8-8b1b-ca03d255574b/scratchpad/ev/`.

- Large: `before-large.png` (trống), `step1-large.png`, `step2-large.png`, `final-large.png`.
- Medium: `before-medium.png` và `step2-medium.png` giống nhau về bố cục; `final-medium.png`.
- Small: không có trên desktop. Bản xem trước trong thư viện Edit Widgets do renderer hệ thống vẽ:
  `gallery-small.png`. `gallery-whatsup.png` cho thấy cả ba cỡ vẽ đúng; trước khi sửa, bản xem trước cỡ lớn trống.
- Sáng và tối: `light-widgets.png`, `dark-widgets.png`.

## Nghiệm thu widget lớn (cú bấm chuột thật)

| Bước | Kết quả | Bằng chứng |
|---|---|---|
| Chạm thân hàng | PASS | Bấm hàng 'filler 4': app ghi `list.shown active=true`, danh sách mở với 'filler 4' mở rộng ở đầu và đã đọc (`rowtap-list.png`) |
| Chạm ✓ của hàng | PASS | Hàng 'note' chuyển đã đọc và mất ✓, các hàng chưa đọc giữ ✓, không có `list.shown` (app không mở) (`tick-after.png`) |
| `acceptance-widget.sh 2` | PASS | Xấu nhất mỗi vòng 1434, 1580, 2021, 1989, 4353 ms. Riêng large: 37–98 ms. `top 5` ở đầu cả hai widget và đầu danh sách (AX, `c2-large.png`, `c2-medium.png`) |
| `read` (pill "Đã đọc" của widget lớn) | PASS | `widget.intent` → `inbox_drained` sau 220 ms → server `item.read` seq 929. Pill biến mất ở cả hai widget, danh sách hiện "Đã đọc" |
| `checklist` | 5/6 PASS | 1 bố cục và số chưa đọc (27 ở widget và danh sách), 2 hàng vừa và được cắt, 3 ✓, 4 chạm khi app đã thoát (seq 939), 6 sáng và tối: PASS. **5 FAIL vì câu hỏi đã cũ**: script hỏi "chạm thân hàng không làm gì?", nhưng thiết kế hiện nay cho chạm hàng mở app tại mục đó, và đúng là nó mở. Đã trả lời đúng sự thật là "n". |

Mọi mục thử đã được script xoá (204). Cuối lượt, `GET /items` còn 0 mục có nguồn `acceptance-*`.

## Test và build

- `cd apps/macos/OSWidgetKit && swift test`: 351 test, 31 suite đều qua.
- `xcodegen generate && xcodebuild ... -configuration Debug ... build`: `BUILD SUCCEEDED`. Có 6 cảnh báo main-actor
  ở `maxContextLines`, `maxDefinitionLines`, `maxSynonyms`, đều có từ trước và không nằm trong file đã sửa. Derived
  data đã xoá ngay sau đó; `pluginkit` vẫn chỉ có một plug-in.

## Trạng thái máy

- Đang cài bản Release dựng từ nội dung của `00812a0`. Một `OSWidget`, một `OSWidgetWidget`; `preflight` PASS.
  `pluginkit` có đúng một plug-in trong `/Applications`.
- Chế độ tối đã trả về bật như lúc đầu. Các app đã ẩn để chụp đã hiện lại. Thư viện Edit Widgets đã đóng, ô tìm
  kiếm đã xoá. Không thêm hay gỡ widget nào.
- Không đụng Keychain, App Group, pluginkit, LaunchServices, mạng, Worker, `supabase/` hay `crates/`. Không in giá
  trị bí mật nào.

## Câu hỏi chưa giải quyết

- Câu 5 của `checklist` ("chạm thân hàng không làm gì") đã cũ so với thiết kế hiện nay. Nên sửa lời nhắc thành "chạm
  thân hàng mở app tại mục đó" trong một thay đổi riêng. Phiên này không sửa vì nằm ngoài phạm vi.
