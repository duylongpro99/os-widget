# Hướng dẫn cài đặt, token, tài khoản và loại nội dung mới

Hướng dẫn này đủ để cài lại app trên một Mac mới, liên kết Mac với một tài khoản, cấu hình token cho một bên gửi mới và cho script, hiểu những gì app báo khi lỗi, thêm một loại nội dung mới và vận hành tài khoản (mục 8). Mọi lệnh dưới đây đã chạy thật trên MacBook trong [Giai đoạn 5](roadmap.md#giai-đoạn-5-hoàn-thiện); thiết kế nằm ở [architecture.md](architecture.md). Hướng dẫn không ghi giá trị token, khoá hay URL nào: chỗ nào cần thì nó chỉ nêu tên biến môi trường hoặc tên mục Keychain.

## 1. Cài app trên một Mac

### Yêu cầu

- macOS có Xcode (đã kiểm với macOS 26) và công cụ dòng lệnh của Xcode.
- XcodeGen: `brew install xcodegen`.
- Một Apple ID đã đăng nhập trong Xcode (Settings → Accounts). Gói Personal Team miễn phí là đủ. Mã Team của Apple ID đó là `DEVELOPMENT_TEAM`; repo đang đặt Team `22LZWPB3XL` trong `apps/macos/project.yml`. Trên Mac của một Apple ID khác, sửa đúng một dòng này: App Group (`<TeamID>.os-widget`) và `AppGroupID` trong `Info.plist` đều suy ra từ nó.
- Tuỳ chọn, để chạy test: Rust (`cargo`) cho crate Rust và `swift test` cho package `OSWidgetKit`.

### Build và cài

Đây là chỗ duy nhất ghi lệnh cài; các file khác trỏ về đây. Ký bằng Personal Team theo nhánh "A đạt" của thử nghiệm A: bản ký này vẫn mở được và widget vẫn đọc được App Group sau 8 ngày (kiểm ngày 2026-11-30, xem [báo cáo ngày 8](../plans/261127-2230-m5-hoan-thien/reports/a-day-8.md)). Vì vậy **không cần build lại định kỳ**.

```sh
cd apps/macos
xcodegen generate
build_dir="$(mktemp -d)"
xcodebuild -project OSWidget.xcodeproj -scheme OSWidget -configuration Release \
  -derivedDataPath "$build_dir" -allowProvisioningUpdates build

pgrep -x OSWidget >/dev/null && osascript -e 'tell application id "local.oswidget.app" to quit'
sleep 2
backup_dir="$(mktemp -d)"   # sao lưu bản đang cài để quay lại nếu cần
for app in /Applications/OSWidget.app "/Applications/What's up.app"; do
  if [ -e "$app" ]; then ditto "$app" "$backup_dir/$(basename "$app")"; fi
done
echo "bản cũ (nếu có) sao lưu ở $backup_dir"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
if [ -e /Applications/OSWidget.app ]; then   # bản cài trước khi đổi tên file app
  "$lsregister" -u /Applications/OSWidget.app
  rm -rf /Applications/OSWidget.app
fi
rm -rf "/Applications/What's up.app"
ditto "$build_dir/Build/Products/Release/What's up.app" "/Applications/What's up.app"
pkill -x OSWidgetWidget || true   # dừng extension widget cũ để hệ thống nạp bản mới
open "/Applications/What's up.app"
rm -rf "$build_dir"
```

Lệnh `pkill` là bắt buộc: tiến trình extension của widget vẫn giữ binary cũ trong bộ nhớ sau khi `ditto` thay file, nên widget tiếp tục vẽ bản cũ cho tới khi tiến trình đó dừng; khi nó dừng, hệ thống tự chạy lại extension từ file mới ở lần nạp timeline kế tiếp. Xoá thư mục build ngay sau khi cài là có chủ đích, xem mục "Gỡ widget trùng" bên dưới. Việc cài lại không đụng Keychain hay `store.json`, nên cấu hình và danh sách mục còn nguyên.

Kiểm sau khi cài:

```sh
codesign --verify --deep --strict "/Applications/What's up.app" && echo ok
codesign -d --entitlements - "/Applications/What's up.app" 2>&1 | grep -E "app-sandbox|network.client|application-groups"
pluginkit -m -v -i local.oswidget.app.widget
```

Kỳ vọng: chữ ký đạt; app có `app-sandbox`, `network.client` và App Group `<TeamID>.os-widget`; `pluginkit` liệt kê đúng một plug-in, `/Applications/What's up.app/Contents/PlugIns/OSWidgetWidget.appex`. Widget không có `network.client`: chỉ app gọi server.

Nếu `xcodebuild` báo không có chứng chỉ ký, mở Xcode một lần, đăng nhập Apple ID rồi chạy lại; `-allowProvisioningUpdates` sẽ tạo chứng chỉ Apple Development. Lần cài đầu có thể hiện hộp thoại Keychain hay Gatekeeper để xác nhận bản ký development; `spctl -a -vv` báo `rejected` với bản chưa notarize là bình thường.

### Cấu hình app

Bấm chuột phải (hoặc Control-bấm) lên icon trên thanh menu, chọn "Cài đặt…". Tab "Kết nối" có hai phần:

1. **Máy chủ.** Nhập URL `https://…workers.dev` của Worker, bấm "Lưu". URL lưu trong `UserDefaults` của app.
2. **Tài khoản.** Nhập gmail, bấm "Liên kết máy này".
   - Gmail chưa có tài khoản: tài khoản được tạo ngay, không gửi email xác thực.
   - Gmail đã có tài khoản (máy thứ hai, hoặc cài lại): app hiện "Gmail này đã có tài khoản. Nhập mã từ máy Mac đã liên kết." Trên một Mac đã liên kết, mở "Mã đăng nhập web…" ở menu trạng thái (hoặc nút "Mã đăng nhập web" trong Cài đặt), nhập mã 6 số đó vào ô mã rồi bấm lại "Liên kết máy này". Mã sống 5 phút.

Liên kết xong, app lưu token của máy trong Keychain (service `local.oswidget.app`, account `client-token`), tự lấy URL và khoá publishable của Supabase từ `GET /me` (không còn ô nhập tay token hay khoá Supabase), rồi chạy một vòng sync; log có `sync.start`, `realtime.state joined` và `sync.applied`. Chưa có URL Worker hoặc chưa liên kết thì app chỉ báo "Chưa cấu hình máy chủ".

Đã liên kết thì tab hiện gmail, "Mã đăng nhập web" và "Huỷ liên kết". "Huỷ liên kết" (không hỏi lại) gỡ máy khỏi tài khoản, đăng xuất mọi phiên web của tài khoản, xoá token khỏi Keychain và xoá các mục đã đồng bộ; lời nhắc cục bộ giữ nguyên.

Tab "Từ vựng" có "Ngôn ngữ dịch": "Theo máy" (ngôn ngữ đầu tiên của macOS) hoặc một ngôn ngữ có trong các thẻ đã nhận. Lựa chọn lưu trên máy, đổi là thẻ, popup và widget hiện bản dịch đó ngay; thẻ không có bản dịch ngôn ngữ đó hiện nghĩa gốc.

Tab "Nhắc nhở" quản lý nhắc nhở chỉ chạy trên Mac này, không cần server: "Thêm nhắc nhở…" mở sheet nhập tiêu đề, nội dung và lịch, mỗi N phút dùng máy hoặc một giờ trong ngày với các thứ chọn sẵn; mỗi dòng có công tắc bật/tắt, nút sửa và nút xoá. Dưới danh sách là hai ngưỡng dùng chung: "Nghỉ bao lâu thì tính lại từ đầu" (mặc định 5 phút) và "Nhắc bù khi máy thức nếu trễ không quá" (mặc định 60 phút, 0 là không nhắc bù). Mọi thay đổi có hiệu lực ngay. Nhắc nhở hiện như popup và một dòng trong danh sách và widget; tắt popup của chúng ở mục "Nhắc nhở" trong "Popup tự mở". Chi tiết ở [architecture §6](architecture.md#nhắc-nhở-cục-bộ).

### Thêm widget

Chạy app đã ký ít nhất một lần, bấm chuột phải lên desktop, chọn "Edit Widgets…", tìm "What's up" (các mục mới nhất, cỡ nhỏ, vừa hoặc lớn) hoặc "Từ của giờ này" (từ vựng, cỡ nhỏ hoặc vừa) và kéo ra desktop. File app (`What's up.app`) và mục trong Login Items đọc là "What's up", nhưng tiến trình vẫn là `OSWidget` (`pgrep -x OSWidget`, log lọc `process BEGINSWITH "OSWidget"`). Bundle id, Keychain và App Group giữ nguyên, nên cài bản mới, kể cả lần đầu đổi tên file app cũ, không mất token hay danh sách mục. Ở lần chạy đầu sau khi file app đổi chỗ hay đổi tên, app đăng ký lại mục Login Items (log `login.migrate`) để mục đó mang tên và đường dẫn mới, trừ khi người dùng đã tắt "Mở khi đăng nhập" bằng menu của bản này trở về sau. Bản cài trước khi đổi tên không ghi lại lựa chọn đó, nên nếu máy đó đã tắt "Mở khi đăng nhập", lần chạy đầu sau khi đổi tên sẽ bật lại một lần; tắt lại trong menu thì lựa chọn được ghi nhớ từ đó.

### Gỡ widget trùng

Một bản build nằm trong derived data cũng được macOS đăng ký thành một widget thứ hai cùng bundle id, nên gallery có hai widget "What's up". Cách tránh là xoá thư mục build ngay sau khi cài như trên. Nếu đã có widget trùng:

```sh
pluginkit -m -v -i local.oswidget.app.widget     # liệt kê mọi plug-in, thấy đường dẫn của từng bản
pluginkit -r /đường/dẫn/tới/OSWidgetWidget.appex  # gỡ bản không nằm trong /Applications
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
  -u "/đường/dẫn/tới/What's up.app"
rm -rf /đường/dẫn/tới/thư-mục-build
```

Sau đó `pluginkit -m` phải còn đúng một dòng.

### Chạy khi đăng nhập

App tự đăng ký `SMAppService.mainApp` ở lần chạy đầu (log category `login`: `login.set enabled=true`) và chỉ đổi theo lựa chọn của người dùng ở menu sau đó. Kiểm trong System Settings → General → Login Items. Lưu ý về mức chứng minh: việc app tự chạy sau một lần đăng xuất thật **chưa được kiểm trên máy thật**; operator đã chấp nhận mục này không kiểm (xem [báo cáo ngày 8](../plans/261127-2230-m5-hoan-thien/reports/a-day-8.md), mục 4). Bằng chứng duy nhất là bản đăng ký thành công ở lần chạy đầu trong [báo cáo nghiệm thu M2](../plans/261123-1547-m2-menu-bar-app/reports/acceptance.md).

## 2. Token

Worker nhận ba loại thông tin xác thực ([architecture §4.1](architecture.md#41-api-của-worker)):

| Loại | Gọi được | Ai giữ |
|---|---|---|
| Token publish (secret `PUBLISH_TOKEN` của Worker) | `POST /items`, các route `/packs` (quản lý và nhập gói) | Bên gửi: CLI, workflow, cron; chủ gói khi nhập file |
| Token máy (mỗi máy một token, server chỉ giữ SHA-256) | `GET /items`, `GET /events`, `PATCH` và `DELETE /items/{id}`, `POST /items/{id}/known`, `/me` | App trên mỗi Mac đã liên kết; script nghiệm thu (mục 8) |
| Phiên web (cookie `wu_session`) | các route `/api/` của trang web | Trình duyệt sau khi đăng nhập bằng mã |

Lộ token publish không cho phép đọc nội dung. Dùng sai loại cho endpoint thì Worker trả 403; thiếu hoặc sai thì 401. Secret `CLIENT_TOKEN` cũ đã bỏ: token máy không đặt ở Worker mà nằm trong bảng `devices`.

Nơi đặt từng token, không bao giờ ghi vào repo:

- **App (token máy).** App tự nhận khi liên kết (mục 1) và giữ trong Keychain (service `local.oswidget.app`, account `client-token`). Không nhập tay.
- **CLI trên máy của bạn (token publish).** Lệnh `os-widget` chỉ nhận token qua biến môi trường `OS_WIDGET_PUBLISH_TOKEN` và URL qua `OS_WIDGET_SERVER` (hoặc cờ `--server`); token không bao giờ đi qua cờ. Bản sao trong Keychain của chủ dự án nằm ở service `os-widget-publish-token` (và `os-widget-client-token` cho token máy dùng với script nghiệm thu, lấy bằng `scripts/new-device-token.sh`, mục 8). Đọc vào biến ngay trong lệnh dùng nó, không in ra:

  ```sh
  OS_WIDGET_SERVER="https://…" \
  OS_WIDGET_PUBLISH_TOKEN="$(security find-generic-password -s os-widget-publish-token -w)" \
    os-widget publish --source thu --title "Thử"
  ```

  Không chạy `security … -w` một mình, không `echo` hay `cat` token, không bật `set -x`.
- **Bên gửi.** Đặt token publish ở chỗ chứa secret của nơi chạy: repo variable `OS_WIDGET_SERVER` và repo secret `OS_WIDGET_PUBLISH_TOKEN` của GitHub Actions (blog); hai biến cùng tên trong `~/.hermes/.env` (Hermes). Mục do bên gửi publish thuộc tài khoản chủ dự án.
- **Worker.** Secret của Worker: `PUBLISH_TOKEN` và `SUPABASE_SERVICE_ROLE_KEY` (khoá service role của project Supabase), đặt bằng `npx wrangler secret put <tên>` trong `crates/worker`. Biến thường nằm ở `[vars]` của `crates/worker/wrangler.toml`: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` (app nhận qua `GET /me`) và `WEB_ORIGIN` (origin phục vụ trang web, mục 8). Thiếu secret service role thì mọi request cần cơ sở dữ liệu đều lỗi.

### Đổi token

- **Token publish.** Sinh giá trị mới (`openssl rand -hex 32`, đừng dán ra nơi có log), đặt bằng `npx wrangler secret put PUBLISH_TOKEN` trong `crates/worker` (có hiệu lực ngay, không cần deploy lại), rồi cập nhật mục Keychain `os-widget-publish-token`, secret của GitHub Actions và `~/.hermes/.env`. Với Hermes, khởi động lại gateway (`hermes gateway restart`) vì môi trường script dựng lúc gateway chạy.
- **Token máy của một Mac.** "Huỷ liên kết" rồi liên kết lại (mục 1). Gmail đã có tài khoản nên lần liên kết lại cần mã từ một máy khác của tài khoản (Mac khác, hoặc token script của mục 8 qua `POST /me/login-code`).
- **Token của script.** Tạo token mới bằng `scripts/new-device-token.sh`, xoá dòng `devices` của token cũ (mục 8).

## 3. App báo gì khi lỗi

App có năm trạng thái đồng bộ. Trạng thái hiện ở dòng đầu menu chuột phải và ở một dải dưới tiêu đề danh sách; không bao giờ mở popup.

| Trạng thái | Dòng hiện ra | Icon | Khi nào | Xử lý |
|---|---|---|---|---|
| `ok` | không hiện gì | bình thường | Vòng sync gần nhất thành công | Không cần làm gì |
| `offline` | "Ngoại tuyến · đồng bộ lần cuối HH:mm" | không đổi | Vòng sync hỏng và máy không có đường mạng | Chờ có mạng; app tự đồng bộ khi mạng trở lại |
| `server_unreachable` | "Máy chủ không phản hồi · đồng bộ lần cuối HH:mm · thử lại lúc HH:mm" | tam giác cảnh báo | Máy có mạng nhưng server hỏng tới 120 giây, hoặc circuit đang mở | Chờ, hoặc bấm "Thử lại ngay"; kiểm URL Worker và trạng thái Worker/Supabase |
| `auth_failed` | "Máy này chưa liên kết hoặc đã bị huỷ liên kết" (401) hoặc "Token sai (lỗi 403)" | tam giác cảnh báo | Server trả 401 (token máy không còn: máy bị gỡ khỏi tài khoản) hoặc 403 | 401: app đã xoá token và tài khoản đã lưu; bấm "Mở Cài đặt…" và liên kết lại (mục 1). 403: kiểm URL Worker trỏ đúng Worker |
| `not_configured` | "Chưa cấu hình máy chủ" | bình thường | Thiếu URL Worker hoặc token | Nhập cấu hình ở "Cài đặt…" |

Thêm ngày `dd/MM` vào "đồng bộ lần cuối" khi lần đó không phải hôm nay, và "chưa đồng bộ lần nào" khi chưa có. Log `sync.status state=<ok|offline|server_unreachable|auth_failed|not_configured>` chỉ ghi khi trạng thái đổi.

Câu chữ "Ngoại tuyến" chưa được nhìn trên máy thật (operator chấp nhận không kiểm); hành vi của nó được test bằng `SyncStatusTests` và `SyncEngineTests`.

### Circuit breaker và giới hạn tần suất

Để app không gọi dồn khi server lỗi (số liệu nằm ở `Sync/CircuitBreaker.swift`, `Sync/RequestBudget.swift`, `Sync/RealtimeSignal.swift`):

- **Mở circuit sau 5 vòng sync hỏng liên tiếp** khi máy có mạng. Lỗi tính là: mạng, 5xx, 408, 429. Mất mạng, 404 hay body hỏng không tính.
- **Thời gian nghỉ** khi circuit mở: 30 giây, gấp đôi sau mỗi vòng thử hỏng, tối đa 15 phút, nhân hệ số ngẫu nhiên ±20% (nên một lần nghỉ dài nhất là 18 phút). Hết nghỉ thì chạy đúng một vòng thử; thành công thì circuit đóng và thời gian nghỉ về 30 giây. Trong lúc nghỉ, mọi trigger (poll, mạng có lại, thao tác mới) không gọi server.
- **429 hoặc 503 có `Retry-After`**: nghỉ ít nhất bằng giá trị đó, chặn ở 15 phút.
- **401 hoặc 403**: app dừng mọi vòng tự động cho tới khi đổi cấu hình (hàng đợi thao tác được giữ), trừ một vòng thử mỗi 30 phút. Lưu cấu hình mới đóng circuit và chạy một vòng ngay.
- **Giới hạn tần suất**: mỗi request tới Worker lấy một token của bucket 20 request; hết thì cứ 6 giây thêm một request (tối đa khoảng 10 mỗi phút khi đã dùng hết đợt đầu). Vòng đang dở hết token thì dừng trước request tiếp theo và chạy lại khi có token; không mất thao tác nào. Log `sync.rate_limited wait_ms=<n>`.
- **Realtime**: nối lại có jitter và tối đa 20 lần mở socket mỗi giờ (`realtime.reconnect_limited`).
- **Máy thức dậy** xoá đoạn lỗi và bộ đếm khi circuit đang đóng, nên không có cảnh báo nháy ngay sau khi thức; circuit đang mở giữ nguyên thời gian nghỉ.
- **"Thử lại ngay"** (mục trong menu khi `server_unreachable` hoặc `auth_failed`) chạy đúng một vòng thử, kể cả khi chưa hết nghỉ; thử hỏng thì circuit mở lại với thời gian nghỉ dài hơn.

Chuỗi thấy thật trên MacBook ngày 2026-11-30 (xem [báo cáo cài lại](../plans/261127-2230-m5-hoan-thien/reports/macbook-install.md)):

- **Token sai** (token client sai): `sync.circuit state=auth_blocked … cooldown_s=1800`, `sync.status state=auth_failed`. Icon thành tam giác, dòng đầu "Token sai (lỗi 401)", có "Mở Cài đặt…". Nhập lại token đúng: `sync.circuit state=closed`, `sync.applied`, icon trở lại bình thường. Lưu ý một bẫy thật đã gặp: token nhập thiếu ký tự vẫn bị 401 và vòng sau lưu vẫn báo tam giác; so độ dài token, đừng nghi app.
- **URL Worker sai khi máy có mạng**: `sync.retry in=2s`, `4s`, `8s`, `16s`, rồi ở vòng hỏng thứ 5 sau 32 giây thì `sync.circuit state=open failures=5 cooldown_s=27` và `sync.status state=server_unreachable`. Cảnh báo hiện sau 32 giây chứ không đợi 120 giây, vì circuit đang mở được coi là `server_unreachable` ngay. Menu hiện giờ thử lại.
- **Giữ URL sai hơn 10 phút**: các lần nghỉ thực là 27, 67, 115, 193, 394 và 836 giây (danh định 30, 60, 120, 240, 480, 900, trong khoảng ±20%), mỗi lần hết nghỉ có đúng một vòng thử. Số request không quá 3 mỗi phút, dưới giới hạn 10 mỗi phút.
- **"Thử lại ngay"**: một lần bấm chạy đúng một vòng (`sync.circuit state=half_open`, `sync.start`, rồi mở lại với thời gian nghỉ lâu hơn).
- Đặt lại URL đúng thì `sync.circuit state=closed` và trạng thái trở về `ok` sau khoảng một giây.

Chuỗi "Token sai" ở trên là của bản trước Giai đoạn 7, khi token nhập tay. Từ Giai đoạn 7, 401 làm app xoá token máy và tài khoản đã lưu; cách xử lý là liên kết lại.

## 4. Thêm một bên gửi

Một bên gửi chỉ cần gọi `POST /items` với token publish (envelope ở [architecture §3](architecture.md#3-envelope)). Chọn:

- **`source`**: tên bên gửi, hiện trên thẻ; một tên cố định cho mỗi bên, ví dụ `cris-blog`, `hermes`, `vocab-cron`.
- **`dedupe_key`**: một khoá ổn định cho mỗi sự kiện, với tiền tố là tên bên gửi: `blog:<slug>:pr`, `hermes:<tên job>:<thời điểm chạy>`. Gửi lại cùng khoá không tạo mục mới (server trả 200 với `id` cũ), nên bên gửi có thể thử lại an toàn. Khoá cố định đi với `ttl` ngắn có thể nhận 200 mà không có mục nào hiện ra (xem §4.1).
- **`priority`**: `normal` (mặc định) có thể mở popup; `low` không tự mở popup (mục vẫn vào danh sách và widget). Popup còn phụ thuộc cài đặt theo từng `kind`, chế độ yên lặng và việc danh sách có đang mở.
- **`ttl`**: số giây mục còn tồn tại; bỏ trống là 7 ngày. Thông báo "bài chờ duyệt" dùng 7 ngày; thẻ từ vựng dùng 1 ngày.

Ví dụ CLI (`cargo install --path crates/cli --locked` đặt `os-widget` vào `~/.cargo/bin`):

```sh
export OS_WIDGET_SERVER="https://…"            # URL Worker
export OS_WIDGET_PUBLISH_TOKEN="…"             # lấy từ nơi chứa secret, không gõ vào lịch sử shell
os-widget publish --source my-agent --title "Xong việc X" --summary "3 tệp đổi" \
  --link "https://…" --dedupe-key "my-agent:job-42" --priority normal --ttl 86400
```

Lệnh in `id` của mục. Mã thoát 2 khi envelope sai (nêu trường sai), 1 với lỗi khác; `--dry-run` chỉ validate. Đọc envelope đầy đủ từ `--file <đường dẫn>` hoặc `-` (stdin) khi cần `kind` khác `notification`.

Ví dụ `curl`, cùng envelope:

```sh
curl -sS -X POST "$OS_WIDGET_SERVER/items" \
  -H "Authorization: Bearer $OS_WIDGET_PUBLISH_TOKEN" -H "Content-Type: application/json" \
  --data '{"v":1,"kind":"notification","source":"my-agent","title":"Xong việc X","summary":"3 tệp đổi","dedupe_key":"my-agent:job-42","body":{}}'
```

201 là mục mới, 200 là mục đã có cùng `dedupe_key`; 400 trả `field` và `message` của lỗi; 401 hoặc 403 là sai token hoặc sai loại token.

Hai bên gửi thật đã chạy, xem cách nối (không chép cấu hình) trong báo cáo của chúng:

- **Nhóm agent blog**: workflow `notify-os-widget.yml` trong repo blog, bắn khi GitHub App mở PR bài mới, `source` `cris-blog`, `dedupe_key` `blog:<slug>:pr`. Xem [báo cáo bên gửi blog](../plans/261127-2230-m5-hoan-thien/reports/producer-blog.md), kèm lần kiểm với PR thật.
- **Hermes**: một cron job `no_agent` của chính Hermes chạy `~/.hermes/scripts/os-widget-publish.sh`, đọc kết quả mỗi lần chạy của job đã chọn rồi gọi `os-widget publish` với `source` `hermes`. Xem [báo cáo Hermes và bộ sinh từ vựng](../plans/261127-2230-m5-hoan-thien/reports/producer-hermes-vocab.md).
- **Bộ sinh từ vựng** không phải bên gửi ngoài: Cron Trigger của Worker `*/5 * * * *` gọi hàm SQL `vocab_tick`, gửi cho mỗi người dùng một thẻ `vocab-cron` theo chu kỳ riêng của người đó (đặt ở trang Thư viện trên web, [architecture §4.5](architecture.md#45-tài-khoản-phiên-web-và-gửi-theo-từng-người)). Mục vào gói chỉ bằng một đường: nhập file đã dịch sẵn bằng `os-widget pack import` (mục 7, [architecture §4.4](architecture.md#44-bộ-từ-vựng)).

## 5. Thêm một loại nội dung mới

Làm theo ba việc ở [architecture §3.3](architecture.md#33-quy-tắc-tiến-hoá). Ví dụ thêm `kind` tên `poll`:

1. **Kiểu Rust dùng chung (crate `envelope`).** Thêm một biến thể vào enum `Body` ở `crates/envelope/src/lib.rs` (và tên `kind` trong hàm trả tên ngay bên dưới nó), kiểu của `body` trong một file mới cạnh `crates/envelope/src/vocab.rs` và `generic.rs`, và nhánh `"poll" => …` ở `crates/envelope/src/parse.rs`, cùng các kiểm riêng của loại này (như `check_vocab`). Thêm test ở `crates/envelope/tests/` (như `vocab.rs`, `parse.rs`): một envelope hợp lệ, và mỗi lỗi nêu đúng `field`. Worker và CLI dùng chung `envelope::parse`, nên không phải sửa chỗ nào khác ở đó; chạy `cargo test --workspace`.
2. **Kiểu và view ở client (`apps/macos/OSWidgetKit/Sources/OSWidgetKit/`).** Kiểu `Codable` hoặc kiểu bao `JSONValue` ở `Model/` (xem `Model/VocabContent.swift`) và một case mới của `ItemContent` ở `Model/Item.swift`; view đầy đủ ở `Cards/` (xem `Cards/VocabCardView.swift`) và nhánh tương ứng trong `Cards/CardView.swift`.
3. **Bố cục rút gọn cho widget.** Một view ở `Cards/Compact/` (xem `CompactVocabView.swift`) và một case mới trong `switch` ở `Cards/Compact/CompactCardView.swift`. Test ở `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/`: `ModelDecodingTests.swift`, `CardsTests.swift`, `CompactCardTests.swift` (chạy `swift test` trong `apps/macos/OSWidgetKit`).
4. **Deploy Worker** để `POST /items` chấp nhận `kind` mới: từ `crates/worker`, `npx wrangler deploy`. Máy deploy cần `worker-build` (`cargo install worker-build`), target Wasm (`rustup target add wasm32-unknown-unknown`) và `wrangler` (qua `npx`). Sau đó cài lại app theo mục 1 để có view mới.

Trong lúc app chưa cập nhật, một `kind` lạ vẫn hiện `title` và `summary` ở popup, danh sách và widget (view dự phòng), và client bỏ qua block lạ. Thêm trường tuỳ chọn không đổi `v`; đổi nghĩa hoặc bỏ trường thì tăng `v`.

## 6. Migration và sao lưu

Schema nằm trong `supabase/migrations/`, mỗi file một mốc thời gian (`YYYYMMDDHHMMSS_tên.sql`). Mỗi plan thêm file migration của riêng mình với mốc của riêng mình, không sửa file đã lên live.

**Thử trên máy trước.** Cần Docker và Supabase CLI. Trong thư mục repo:

```sh
supabase start        # lần đầu tải image; chỉ cần cơ sở dữ liệu thì thêm -x với các dịch vụ khác
supabase db reset     # dựng lại cơ sở dữ liệu cục bộ từ mọi migration
supabase test db      # chạy các test pgTAP trong supabase/tests/
supabase stop         # khi xong
```

`supabase/config.toml` trỏ tới `supabase/seed.sql`, file này chưa có; `db reset` chỉ in cảnh báo `no files matched pattern` rồi chạy tiếp.

**Đưa lên live.** Chạy từ thư mục repo, trên nhánh đã gộp vào `main`:

1. Nối project một lần: `supabase link --project-ref gykrhmpliphrcpiryzuq`.
2. Sao lưu ra ngoài repo, trước mọi migration: `supabase db dump --linked -f <thư mục ngoài repo>/before-<tên>.sql` (schema), và `supabase db dump --linked --data-only -f <thư mục ngoài repo>/before-<tên>-data.sql` (dữ liệu). Ghi tên file vào báo cáo, không chép nội dung.
3. Chặn trước khi đẩy: `supabase migration list --linked` không được có phiên bản chỉ có ở remote (cột Local trống). Có thì một worktree hoặc nhánh khác đã đẩy migration chưa gộp vào nhánh này: dừng, gộp `main` trước. Các plan chạy song song đẩy lần lượt, plan nào gộp vào `main` trước thì đẩy trước.
4. `supabase db push --dry-run` chỉ được liệt kê đúng các file mới của plan; rồi `supabase db push`.
5. Kiểm kết quả theo plan, rồi deploy Worker nếu mã Worker đổi: `npx wrangler deploy` trong `crates/worker`.

**Gỡ một migration.** Migration có thay đổi khó đảo ngược kèm một script gỡ ở `supabase/rollback/<phiên bản>_<tên>.down.sql`. `db push` không chạy thư mục này. Chạy tay trong một transaction, với `SUPABASE_DB_URL` là URI kết nối của project:

```sh
psql "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -1 -f supabase/rollback/20261203000000_language_packs.down.sql
```

Script gỡ cũng xoá phiên bản đó khỏi `supabase_migrations.schema_migrations`, nên lần `db push` sau áp lại được. Đầu mỗi script ghi rõ dữ liệu nào bị mất khi gỡ. Sau khi gỡ, deploy lại commit Worker trước đó nếu bản mới cần schema mới. Khôi phục cả bản dump ở bước 2 là cách cuối cùng: nó xoá luôn mọi thay đổi các plan khác đã đưa lên sau bản dump.

## 7. Nhập gói từ file

Nhập file là cách duy nhất đưa mục (từ, cụm từ, thành ngữ, kết hợp từ) vào một gói ngôn ngữ; lệnh nạp từ từ sách và từ điển cùng route nạp lô từ cũ đã bị gỡ. Chủ gói tự chuẩn bị nội dung và bản dịch theo [định dạng file nhập](pack-import-format.md) (`.xlsx` hoặc `.json`, mỗi file một chiều dịch). Các lệnh dưới đây là `os-widget pack …`, cần `OS_WIDGET_SERVER` và `OS_WIDGET_PUBLISH_TOKEN` như ở mục 2 (đọc token từ Keychain ngay trong lệnh, không in ra); cài CLI như ở mục 4.

1. **Tạo gói** (gói mới là bản nháp, bộ gửi không đọc):

   ```sh
   os-widget pack create my-pack --name "My pack" --source en --target vi \
     --source-note "Tên nguồn|https://…|giấy phép"   # tuỳ chọn, lặp được
   os-widget pack status my-pack                     # direction: en → vi, số mục, số bản dịch theo ngôn ngữ
   os-widget pack list                               # mọi gói, chiều dịch, trạng thái, số mục
   ```

2. **Lấy mẫu**: `os-widget pack template my-pack.xlsx --pack my-pack` (hoặc `.json`) viết một file có sẵn phần đầu của gói và một từ, một thành ngữ, một kết hợp từ làm ví dụ. Với Excel, mọi ô đã định dạng Text; giữ nguyên tiêu đề cột và tên sheet.
3. **Thử trước**: `os-widget pack import my-pack.xlsx --dry-run` kiểm cả file trên server và in số mục sẽ thêm, sửa, giữ nguyên, không ghi gì.
4. **Nhập thật**: `os-widget pack import my-pack.xlsx` in `added N, updated N, unchanged N, other-language translations reset N`. File chọn gói theo khoá `pack` ở phần đầu của nó, không theo cờ.
5. **Nhập lại** cùng file là an toàn: mọi mục báo `unchanged`. Sửa một ô rồi nhập lại thì chỉ mục đó là `updated`. Mục có trong gói mà không có trong file được giữ nguyên; nhập không xoá mục.
6. **Cho người dùng thấy**: `os-widget pack publish my-pack` (bộ gửi theo chu kỳ bắt đầu chọn mục của gói); `os-widget pack unpublish my-pack` đưa về nháp.

**Lỗi.** Nhập là tất cả hoặc không có gì: một mục sai là cả file bị từ chối, không ghi gì, lệnh thoát với mã 2 và in mọi lỗi, mỗi dòng một lỗi. Với Excel, lỗi chỉ ô, ví dụ `items!R9 (gloss): is required` hay `pack!R4 (target_lang): …`; với JSON, lỗi chỉ đường dẫn, ví dụ `items[3].translation.meanings[0].examples: …`. Lỗi bố cục sheet (thiếu sheet, sai tiêu đề, ô kiểu số hoặc ngày) được CLI báo trước khi gửi. File có `source_lang` khác gói hoặc `target_lang` không thuộc gói bị từ chối, ví dụ `target_lang: must be one of the target languages of the pack: vi`. Server nêu tối đa 200 lỗi và đếm phần còn lại. File tối đa 2.000 mục và 5 MB. Sai token: 401; token máy thay vì token publish: 403.

**Thêm ngôn ngữ đích.** `os-widget pack targets my-pack vi,ja`, rồi nhập một file thứ hai có `target_lang` là `ja`. File đó phải lặp lại **y nguyên** phần nguồn của từng mục (mọi cột từ `text` đến `antonyms` và `definition`, `examples`): một mục có phần nguồn khác bản trong gói thì được ghi đè bằng bản mới, và bản dịch các ngôn ngữ khác của mục đó về `pending` (bộ gửi bỏ qua bản dịch `pending`). Khi điều đó xảy ra, lệnh in số ở `other-language translations reset` và một dòng `warning:`; sửa bằng cách nhập lại file của các ngôn ngữ đó. Cách dễ nhất là sao file gốc rồi chỉ sửa các cột `gloss`, `definition_translated`, `examples_translated` và `target_lang`.

**Gỡ một gói thử.** Không có lệnh xoá gói: `os-widget pack unpublish <slug>`, rồi chạy `delete from public.language_packs where slug = '<slug>';` bằng `supabase db query --linked` (project đã link ở mục 6) hoặc `psql "$SUPABASE_DB_URL"`. Mục và bản dịch của gói bị xoá theo (cascade); thẻ đã gửi từ gói còn trong danh sách tới hết `ttl`.

## 8. Tài khoản, web và vận hành

Thiết kế ở [architecture §4.5](architecture.md#45-tài-khoản-phiên-web-và-gửi-theo-từng-người). Lệnh SQL dưới đây chạy bằng `supabase db query --linked` (project đã link ở mục 6) hoặc `psql "$SUPABASE_DB_URL"`; thay mọi giá trị trong `<…>`. Không ghi gmail, token hay mã vào repo hay báo cáo.

### Biến của Worker

| Tên | Loại | Giá trị |
|---|---|---|
| `WEB_ORIGIN` | `[vars]` trong `crates/worker/wrangler.toml` | Origin phục vụ trang web, tức origin `workers.dev` của chính Worker, không có `/` cuối. Rỗng hoặc sai thì mọi request ghi dưới `/api/` bị 403 (Worker so header `Origin`). Khi chạy `wrangler dev` cục bộ, đặt `http://localhost:8787` trong `crates/worker/.dev.vars` (file đã gitignore). |
| `SUPABASE_PUBLISHABLE_KEY` | `[vars]` | Khoá publishable `sb_publishable_…` của project. Không phải secret; app nhận qua `GET /me` để mở Realtime. |
| `SUPABASE_URL` | `[vars]` | URL project Supabase. |
| `PUBLISH_TOKEN`, `SUPABASE_SERVICE_ROLE_KEY` | secret | Như mục 2. |

`CLIENT_TOKEN` không còn được đọc; nếu secret này còn trên Worker thì xoá bằng `npx wrangler secret delete CLIENT_TOKEN` trong `crates/worker`. `npx wrangler deploy` trong `crates/worker` deploy cả Worker lẫn các trang trong `web/` (khối `[assets]`); các trang nằm ở `/`, `/pack?slug=<slug>`, `/library`, `/admin` và `/login` trên cùng origin.

### Gắn tài khoản chủ dự án

Migration `20261214000000_multi_user.sql` tạo dòng chủ dự án (`is_owner`, chưa có email) sở hữu mọi gói đã có, và chuyển chu kỳ, công tắc gửi cũ sang dòng này. Gắn gmail một lần, **trước khi** Worker mới nhận đăng ký, để không ai tạo trước tài khoản với gmail đó:

```sql
select public.owner_bind('<gmail của chủ dự án>');
select email is not null as bound, timezone, interval_minutes, vocab_enabled from public.users where is_owner;
```

Gắn lại cùng gmail không làm gì; gmail khác thì lỗi. Múi giờ của dòng chủ dự án bắt đầu là `UTC`; app Mac tự gửi múi giờ của máy ở lần `GET /me` kế tiếp. Token client cũ của Mac chủ dự án được giữ bằng cách thêm bản băm của nó làm một máy của tài khoản chủ dự án (làm một lần lúc deploy): băm bằng `printf %s "$CLIENT_TOKEN" | shasum -a 256 | cut -d' ' -f1` (không có ký tự xuống dòng), rồi `insert into public.devices (user_id, name, token_hash) select id, 'Mac của chủ dự án', '<bản băm>' from public.users where is_owner;`.

### Liên kết Mac và đăng nhập web

- **Liên kết một Mac**: mục 1, "Cấu hình app".
- **Đăng nhập web**: mở `/login` trên origin của Worker, nhập gmail; trên Mac đã liên kết, mở "Mã đăng nhập web…" ở menu trạng thái, nhập mã 6 số (hoặc "Sao chép" rồi dán). Mã sống 5 phút, dùng một lần, sai 5 lần thì phải lấy mã mới. Phiên web sống 30 ngày; "Đăng xuất" ở menu avatar. Trang `/admin` chỉ mở cho tài khoản chủ dự án.

### Token cho script

Script nghiệm thu (`scripts/acceptance-server.sh`, `acceptance-menu-bar.sh`, `acceptance-widget.sh`, `acceptance-vocab.sh`, `measure-worker.sh`) vẫn đọc biến `CLIENT_TOKEN`, nhưng giá trị giờ là một token máy của tài khoản chủ dự án. Tạo một token riêng cho script, không dùng token trong Keychain của app:

```sh
token="$(scripts/new-device-token.sh '<gmail của chủ dự án>' "Scripts")" \
  && security add-generic-password -U -s os-widget-client-token -a os-widget -w "$token"
unset token
CLIENT_TOKEN="$(security find-generic-password -s os-widget-client-token -w)" scripts/measure-worker.sh "https://…"
```

`scripts/new-device-token.sh <gmail> <tên>` sinh 32 byte ngẫu nhiên dạng base64url, băm SHA-256 ngay trên máy, chỉ gửi bản băm vào `devices` qua `supabase db query --linked` (SQL đọc từ file tạm, không qua tham số dòng lệnh), và in token đúng một lần ra stdout. Bản băm in ra stderr để gỡ sau. Gmail chưa có tài khoản thì lệnh dừng với `no account has the email …` và không tạo gì. Tên máy hiện ở trang quản trị.

### Gỡ một máy lạ khỏi một tài khoản

Web không có danh sách máy. Khi một mã bị lộ và một Mac lạ đã liên kết vào tài khoản, operator gỡ máy đó. Xem các máy của tài khoản (`name` là tên máy Mac lúc liên kết; `last_used_at` cập nhật tối đa một lần mỗi ngày):

```sql
select d.id, d.name, d.created_at, d.last_used_at
from public.devices as d join public.users as u on u.id = d.user_id
where u.email = '<gmail>'
order by d.created_at;
```

Gỡ máy lạ, mọi phiên web và mã đăng nhập đang sống của tài khoản đó trong một câu lệnh:

```sql
with gone as (delete from public.devices where id = '<id của máy lạ>' returning user_id),
     sessions as (delete from public.web_sessions as w using gone where w.user_id = gone.user_id),
     codes as (delete from public.login_codes as c using gone where c.user_id = gone.user_id)
select count(*) as devices_removed from gone;
```

Kết quả phải là `1`. Máy lạ nhận 401 ở request kế tiếp và tự xoá token của nó; các Mac khác của tài khoản vẫn chạy, người dùng đăng nhập web lại bằng mã mới. Gỡ token script theo bản băm thì dùng `where token_hash = '<bản băm>'` thay cho `where id = …`.

