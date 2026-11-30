# Debug: nút đọc trên widget và chip lệch trong danh sách

Ngày 2026-11-30, main ở 6723826. Chỉ chẩn đoán, không sửa mã sản phẩm.

## Kết luận

1. **Widget không có nút "Đã đọc"**: widget trên desktop không chạy appex mới. Tiến trình extension
   `OSWidgetWidget` pid 963 đã chạy từ 24/11 16:40 và vẫn giữ binary cũ trong bộ nhớ. Bản cài 20:07 hôm nay
   thay file trên đĩa nhưng không ai dừng tiến trình đó, nên chronod vẫn nhận timeline do code M3 cũ vẽ: tiêu
   đề "OS Widget", các hàng có dấu ✓ nhỏ màu secondary, không có pill "Đã đọc" hay "Xem chi tiết". Mã Aurora
   hiện tại vẽ nút đúng.
2. **Chip lệch dòng**: chip "Mới nhất" là overlay đặt `padding(12)` ở góc trên phải band
   (`apps/macos/App/MenuBar/ExpandedItemCard.swift:120-122`). Trong khi đó "Thông báo" và "Đã đọc" nằm
   trong HStack cao 26 pt, vì vòng tròn chữ cái đầu cao 26 pt (`:84-95`, `:87`). Hai chip kia được căn giữa
   ở y = 12 + 13 = 25 pt, còn "Mới nhất" có đỉnh ở y = 12 nên tâm của nó ở khoảng 21 pt. Kết quả là "Mới
   nhất" cao hơn 4 pt, đo được trên render.

## Lỗi 1: bằng chứng

| Giả thuyết | Kết quả | Bằng chứng |
|---|---|---|
| Extension đang chạy là bản cũ | **Đúng** | `ps`: pid 963 chạy `.../OSWidgetWidget.appex/.../OSWidgetWidget`, bắt đầu lúc `Tue Nov 24 16:40:42 2026`. `lsof -p 963` cho thấy inode của txt là **261448098**, còn file trên đĩa có inode **265018414** (mtime 20:07:15 hôm nay). Như vậy tiến trình đang chạy một file đã bị thay. |
| (như trên) | **Đúng** | Từ 21:00 đến 21:17, mọi dòng log của pid 963 có dạng `widget.timeline family=large items=6 unread=17 top=…` và không có `widget=… entries=…`. Định dạng đó có từ trước 538e5b3 (19:29 hôm nay). Binary đã cài chứa chuỗi `… top=%{public}s widget=%{public}s entries=%{public}ld` (kiểm bằng `strings`), nên log đang thấy không do binary mới ghi. |
| (như trên) | **Đúng** | Ảnh chụp riêng hai cửa sổ widget của NotificationCenter (`screencapture -l 5140/5139`, chỉ đọc) có tên cửa sổ là "OS Widget", không phải "What's up". Ảnh cho thấy header "OS Widget · 19 chưa đọc", các hàng ✓ và 🗑 nhỏ màu xám, không có hero, pill hay nền Aurora. |
| Đăng ký appex cũ hoặc trùng kind | Sai | `pluginkit -mAvvv` chỉ liệt kê một `local.oswidget.app.widget(0.1)` ở `/Applications/OSWidget.app`, timestamp 13:07:27Z (tức 20:07:27 giờ máy), cùng lúc app mới khởi động. Kind vẫn là `OSWidgetItems`, không đổi sau Aurora. Chỉ có registration của `WidgetProbe` là riêng, không liên quan. |
| Nút không được vẽ (clip, zero-size, Link che, nhánh rendering mode) | Sai với mã hiện tại | Render offscreen `ItemsWidgetContent` thật (harness ngoài repo, 344×164 và 344×344, sáng và tối, palette dusty). Medium và large đều có pill "Đã đọc", "Xem chi tiết" và 🗑. Large có ✓ trên các hàng chưa đọc. Khi mọi mục đã đọc thì không có "Đã đọc" và ✓, đúng thiết kế (`ItemsWidgetView.swift:154`, `ItemRowActions.swift:11`). Nút nằm ngoài `Link` (`ItemsWidgetView.swift:93-97`). |
| Intent chạy nhưng không ghi `widget.intent` | Sai | Chính pid 963 (code cũ) đã ghi `widget.intent action=read id=0eff4339…` lúc 14:46 hôm nay, nên đường log hoạt động. Code mới vẫn ghi dòng đó (`ItemIntents.swift:63`, chuỗi có trong binary). Trong 2 giờ gần nhất không có dòng `widget.intent` nào: không có lần bấm nào tới extension. |
| Prompt của script lỗi thời | **Đúng, góp phần** | Phiên acceptance bảo operator bấm "Đã đọc", nút không tồn tại trên bản vẽ cũ. Script `read` bảo bấm "the check mark" trên mục test, nhưng trong Aurora mục mới nhất là hero, có pill "Đã đọc" chứ không có ✓. Ngoài ra, ảnh màn hình của phiên acceptance cho thấy Ghostty phủ gần hết desktop, nên widget nằm dưới cửa sổ và khó thấy, khó bấm. |

**Appex đã cài có hiện hành không?** File trong `/Applications/OSWidget.app` là hiện hành (build 20:07 từ 6723826,
có chuỗi Aurora như `HeroButtons` và `AuroraInk`). Tuy nhiên widget của operator **không** chạy file đó mà chạy tiến
trình cũ từ 24/11.

**Đề xuất sửa (tối thiểu)**

- `docs/setup-guide.md` (bước cài, dòng 26-28): sau `ditto` và trước `open`, dừng extension cũ bằng
  `pkill -x OSWidgetWidget || true`. chronod sẽ chạy lại binary mới ở lần reload timeline kế tiếp, mà app gọi reload
  ngay khi khởi động. Có thể thêm `pkill -x OSWidget` trước `rm -rf` để app cũ cũng không sống tiếp.
- Riêng máy này, để mở khoá acceptance: `pkill -x OSWidgetWidget`. Phiên acceptance hoặc supervisor nên quyết định
  việc này vì brief cấm đụng vào app đang cài.

**Kiểm tra fail hôm nay, pass sau khi sửa** (preflight, đề xuất đặt ở đầu `scripts/acceptance-widget.sh`):

```bash
pid=$(pgrep -x OSWidgetWidget) && running=$(lsof -a -p "$pid" -d txt -Fi 2>/dev/null |
  awk -F'i' '/^i/{print $2; exit}')   # dòng txt đầu là binary chính
installed=$(stat -f %i /Applications/OSWidget.app/Contents/PlugIns/OSWidgetWidget.appex/Contents/MacOS/OSWidgetWidget)
[[ -z "${pid:-}" || "$running" == "$installed" ]] || { echo "FAIL: widget extension pid $pid runs an older binary"; exit 1; }
```

Hôm nay lệnh này cho 261448098 ≠ 265018414, tức FAIL. Kiểm tra phụ: mọi dòng `widget.timeline` sau khi cài phải có
`widget=`.

**Script acceptance cần sửa prompt cho Aurora**: có.
- `scripts/acceptance-widget.sh:323`, `:366`, `:495`, `:508`: mục test là mục mới nhất, nên prompt cần nói bấm pill
  "Đã đọc" trên mục lớn ở đầu widget, hoặc ✓ trên hàng nếu mục không đứng đầu (chỉ có ở large).
- `:492`: "Medium shows 3 rows, large 6 rows" đã lỗi thời. Aurora có medium chỉ gồm hero, large gồm hero và 4 hàng.
- `:350`, `:498`: "dimmed, no check mark" nên đổi thành "không còn pill Đã đọc hay ✓".

## Lỗi 2: bằng chứng

Render `ExpandedItemCard` thật với `isNewest: true`, rộng 394 pt, sáng và tối, nguồn ngắn ("cli") và dài, cả mục đã
đọc và chưa đọc. Ở mọi biến thể, "Mới nhất" đều cao hơn "Thông báo" và "Đã đọc". Phép đo vùng mực của chữ cái đầu
không có dấu (chữ T của "Thông", chữ M của "Mới"), render @2x, chế độ sáng:

| | T "Thông báo" (pt) | M "Mới nhất" (pt) | Lệch |
|---|---|---|---|
| Hiện tại | 29.0…36.5 | 25.0…32.5 | **4.0 pt, FAIL** |
| Với bản sửa đề xuất (thử trên bản sao ngoài repo) | 29.0…36.5 | 29.0…36.5 | 0.0 pt, PASS |

**Đề xuất sửa**: `ExpandedItemCard.swift:122`, đặt chip vào khung cao bằng hàng và cùng lề trên:
`badge("Mới nhất").frame(height: 26).padding(.top, 12).padding(.trailing, 14)`. Lề phải 14 khớp `.padding(.horizontal, 14)`
của band. Nút thu gọn ở `:124` (26 pt, `padding(10)`) cũng lệch 2 pt theo cùng cơ chế, nên sửa tương tự với
`.padding(.top, 12).padding(.trailing, 14)`. Cách khác là đưa "Mới nhất" vào HStack sau `Spacer` và bỏ
`.padding(.trailing, 84)` khi `isNewest`.

**Render check fail hôm nay**: App target không có test target, nên dùng một harness SwiftPM nhỏ ngoài repo. Harness
phụ thuộc `OSWidgetKit` qua path, chép `ExpandedItemCard.swift`, `ThemeClock.swift` và `ItemKindLabel`, render bằng
`ImageRenderer` (scale 2), rồi so tâm mực chữ cái đầu của "Thông báo" và "Mới nhất". Fail nếu lệch quá 0.5 pt. Nếu fix
muốn có test trong repo, có thể đưa band thành một view nhỏ trong `OSWidgetKit` và viết test geometry với
`onGeometryChange`. Việc đó lớn hơn bản sửa tối thiểu.

Quan sát phụ, ngoài phạm vi: với nguồn dài, cả nguồn lẫn tuổi đều bị cắt ("acce… 8 mi…"). Nếu muốn giữ tuổi đầy đủ,
cho `Text(ageSince:)` ở `:90` `.layoutPriority(1)`.

## Dọn dẹp

Không đụng app đã cài, widget, server, Keychain, App Group hay pluginkit. Harness, ảnh và build tạm trong scratchpad
của phiên này đã xoá. Ảnh màn hình của phiên acceptance chỉ được đọc, không sửa.

## Cập nhật lúc 21:24

Phiên debug không đụng vào tiến trình nào. Trong lúc viết báo cáo, pid 963 đã dừng do người khác hoặc hệ thống, và
lúc 21:23:36 chronod chạy `OSWidgetWidget` pid 69847 với binary mới (inode 265018414, khớp file đã cài). Từ 21:23:39,
log có dạng mới `widget.timeline … widget=items entries=12`. Preflight ở trên giờ PASS. Đây là xác nhận cho nguyên
nhân của lỗi 1. Widget trên desktop bây giờ phải hiện bản Aurora. Bước `read` cần chạy lại với prompt "bấm pill Đã đọc".

## Câu hỏi chưa giải quyết

- Ai đã dừng pid 963 lúc khoảng 21:23? Nên ghi lại trong acceptance để biết bước này nằm trong quy trình cài.
