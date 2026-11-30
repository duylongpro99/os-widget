# Kiểm ngày 8 của thử nghiệm A và chọn nhánh cài

Ngày kiểm: 2026-11-30 (múi giờ Asia/Saigon), MacBook, macOS 26.6.2. Phần máy chạy lúc 09:28 đến 09:30; phần mắt người do operator làm lúc 10:31.

## Kết luận

**Nhánh "A đạt".** WidgetProbe, cài ngày 2026-11-22, vẫn mở được sau 8 ngày và widget "Probe" vẫn đọc App Group. OSWidget (cài lại 2026-11-27, nay là ngày 3) vẫn chạy, vẫn ghi `store.json` và widget vẫn đổi theo thẻ mới. Không đổi mã, không thêm `scripts/build-install-macos.sh`, không build lại định kỳ. Phase 6 cài lại MacBook theo `apps/macos/README.md` (Release ký Personal Team `22LZWPB3XL`, `-allowProvisioningUpdates`, copy vào `/Applications`, `StoreLocation.appGroup`).

## 1. WidgetProbe (phép thử 8 ngày)

| Kiểm | Kết quả |
|---|---|
| Tiến trình | PID 50087 chạy liên tục từ 2026-11-22 21:47:33 (`ps -o lstart=`), đến lúc 09:28 ngày 30 |
| `codesign -dv` | `Identifier=local.oswidget.probe`, `TeamIdentifier=22LZWPB3XL`, `flags=0x10000(runtime)`, ký 2026-11-22 21:47:15 |
| `codesign --verify --deep --strict` | Đạt (mã thoát 0) |
| `spctl -a -vv` | `rejected`, bình thường với bản ký development chưa notarize, giống ngày 1 |
| Provisioning profile | Vẫn không có `embedded.provisionprofile` trong app, nên không có ngày hết hạn profile |
| `pluginkit -m -i local.oswidget.probe.widget` | Thấy `local.oswidget.probe.widget(1.0)`, cả trước và sau khi mở lại |
| Thoát sạch rồi mở lại | `osascript -e 'quit app "WidgetProbe"'` lúc 09:28:5x, `open /Applications/WidgetProbe.app`, PID mới 72568 (lstart 09:28:57) sau khoảng 1 giây, trong ngưỡng 10 giây |
| Bấm "Ghi dữ liệu", widget "Probe" | Operator (2026-11-30 10:3x, qua supervisor, nguyên văn): "1, hiện mốc thời gian vừa ghi / 2. còn". Mục 1: widget "Probe" hiện mốc thời gian vừa ghi, không báo "App Group: lỗi" |

Trả lời câu hỏi mở của ngày 1: mốc 7 ngày của profile miễn phí không áp dụng cho dạng app macOS này (không có profile để hết hạn); chữ ký, App Group và widget vẫn dùng được ở ngày 8.

## 2. OSWidget (ngày 3 của bản cài lại 2026-11-27 21:53:57)

| Kiểm | Kết quả |
|---|---|
| Tiến trình | PID 85275, lstart 2026-11-27 21:53:57 |
| Không có Dock | `lsappinfo`: `type="UIElement"`, không có icon Dock; icon menu bar do tiến trình đang chạy (operator xác nhận widget còn dùng được) |
| Lần ghi store gần nhất | Từ log của app (group container không đọc được từ shell, không đổi quyền): `widget.reload n_today=10 reason=changed` lúc 09:25:26.999, `unread` 20 thành 21. Hai lần trước: 07:44:37 (`n_today=8`) và 08:40:44 (`n_today=9`) |
| Widget đổi khi có thẻ mới | 45 ms sau `widget.reload` lúc 09:25:27, tiến trình `OSWidgetWidget` ghi `widget.timeline family=medium items=3 unread=21` rồi `family=large items=6 unread=21`. Widget extension đọc được store trong App Group |
| Mắt người | Operator: mục 2 "còn": widget OSWidget vẫn hiện thẻ mới |

Log chỉ có các dòng `widget.reload` và `widget.timeline` trong khoảng 07:00 đến 09:30; không có dòng store riêng nào ở subsystem `local.oswidget.app` trong khoảng đó, nên thời điểm ghi store lấy từ `widget.reload` (app gọi sau khi ghi).

## 3. Chọn nhánh

Theo bảng "Nhánh theo kết quả thử nghiệm A" của plan:

- App còn mở được sau 8 ngày: không rơi vào "app không mở".
- Widget còn đọc App Group (WidgetProbe theo mắt operator, OSWidget theo log và mắt operator): không rơi vào "App Group".
- Còn lại là "A đạt": ghi kết quả, không đổi mã.

Ghi chú rủi ro của phase: kiểm này chỉ chứng minh đến ngày 8 với WidgetProbe. Phase 13 nhắc kiểm lại OSWidget trong tuần theo dõi (ngày 8 của bản cài 2026-11-27 là 2026-12-05).

## 4. Checklist 10 (đăng xuất rồi đăng nhập)

**Không kiểm trên máy thật; operator chấp nhận.** Ghi nhận lúc 13:24 ngày 2026-11-30 (Asia/Saigon). Đây không phải kết quả đạt: chưa ai đăng xuất rồi đăng nhập lại để xem app tự chạy.

- Quyết định của operator (chat 2026-11-30 13:23, nguyên văn): "cứ approve lần kiểm này quà cho qua". Operator chấp nhận checklist 10 mà không đăng xuất thật.
- Câu "A2 done" lúc 13:02 cùng ngày không phải một lần đăng xuất: OSWidget vẫn giữ PID 63177 (lstart 10:35:53) và `loginwindow` đã chạy từ 2026-11-22, nên không có phiên đăng nhập mới.
- Việc tự chạy khi đăng nhập chỉ còn được hỗ trợ bởi bằng chứng cũ, không phải bằng chứng ngày 30:
  - `apps/macos/App/LaunchAtLogin.swift` đăng ký `SMAppService.mainApp` ở lần chạy đầu (log category `login`).
  - [Báo cáo nghiệm thu M2](../../261123-1547-m2-menu-bar-app/reports/acceptance.md), mục "Kiểm app đang chạy": lần chạy đầu ghi `login.set enabled=true status=SMAppServiceStatus(rawValue: 1)` (trạng thái `enabled`). Cùng báo cáo ghi mục 10 là "Chờ operator" và chưa bao giờ được đóng bằng một lần đăng xuất.
- Chưa chứng minh: app có tự chạy sau đăng nhập, không icon Dock, và vòng sync đầu có chạy hay không. Phase 13 có thể kiểm lại nếu operator tình cờ đăng xuất trong tuần theo dõi.

## Bảo mật

Báo cáo không chứa token hay secret. Tên chứng chỉ ký (có địa chỉ email Apple ID) cố ý không ghi lại.
