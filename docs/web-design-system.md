# Bộ design web app What's up

Cập nhật: 2026-12-13 (bản marketplace). Trạng thái: bản marketplace **đã được chủ dự án duyệt ngày 2026-12-13**. Bản prototype v2
đã được duyệt ngày 2026-12-07.
Mọi trang web app đều phải theo tài liệu này: trang đăng nhập, cửa hàng, trang gói, thư viện và quản trị trong
[multi-user-web-app phase 4](../plans/261202-1503-multi-user-web-app/phase-04-web-app.md), và trang nhập gói
trong [followup-pack-import-web-page](../plans/261202-1503-multi-user-web-app/followup-pack-import-web-page.md).
Pipeline làm giàu và dịch máy đã bỏ ngày 2026-12-12. Từ bản marketplace (2026-12-13), web không còn trang liên
kết máy, danh sách thiết bị, ngôn ngữ dịch, đăng nhập Clerk, thẻ xem trước và các trang pipeline.
Yêu cầu gốc nằm ở [ticket thiết kế](tickets/web-app-prototype-design.md).

## 1. Bộ design gồm gì

| File | Vai trò |
|---|---|
| [design/web/tokens.css](design/web/tokens.css) | Nguồn chuẩn duy nhất cho màu (năm bảng màu, sáng và tối), khoảng cách, bo góc, cỡ chữ, đổ bóng, thời lượng và easing. |
| [design/web/prototype.html](design/web/prototype.html) | Prototype chuẩn, mở thẳng bằng trình duyệt. Là nguồn tham chiếu cho hình, chữ, trạng thái và chuyển động. Có trang `#/kitchen` (14 component, mọi trạng thái) và `#/spec` (token, đặc tả chuyển động, bảng tương phản). |
| [design/web/mock-data.js](design/web/mock-data.js) | Dữ liệu giả và API giả của prototype, theo bảng API ở [phase 3](../plans/261202-1503-multi-user-web-app/phase-03-worker-auth-and-api.md) (`{error: "<mã>"}` khi lỗi, `null` khi 204). |
| Tài liệu này | Các quy tắc phải giữ khi dựng trang thật, và chỉ chỗ lấy từng phần trong prototype. |

Khi tài liệu này và prototype nói khác nhau, theo tài liệu này rồi sửa prototype cho khớp. Các file
`plans/reports/design-2612*-web-app-prototype-*.html` chỉ là lịch sử, không dùng để tham chiếu.

## 2. Cách dùng khi làm plan

1. **Token.** Chép nguyên `tokens.css` lên đầu `web/assets/app.css`, hoặc nạp nó trước `app.css`. Màu,
   khoảng cách, bo góc, thời lượng và easing chỉ được đặt bằng token. Không viết mã màu hex ở ngoài file token.
2. **CSS component.** Lấy CSS của component từ khối `<style>` trong prototype, giữ nguyên tên class. Các
   khối CSS có tiêu đề theo nhóm (BUTTONS, FIELDS, SWITCH; SURFACES; MARKETPLACE; …).
3. **Chuyển động.** Lấy khối JavaScript "MOTION LAYER" và các hàm `commit`, `toast`, `showBanner`,
   `sparrow`, `setSparrow`, `rollText`, `countTo`, `flyRow`, `scrubScroll`. Giữ đúng thông số ở mục 8.
4. **Không chép cách render.** Prototype dựng giao diện bằng chuỗi `innerHTML` cho nhanh. Trang thật phải
   dựng bằng DOM API và `textContent` cho mọi dữ liệu từ server: tên gói, mô tả, từ, nghĩa, email, nguồn gói
   (phase 4). Các hàm `…HTML()` trong prototype chỉ là bản mẫu về cấu trúc và class.
5. **API.** Thay `WhatsUpMock.request(method, path, body)` bằng `api(path, init)` trong
   `web/assets/session.js` (cùng origin, cookie phiên, JSON). Mã lỗi giữ nguyên: `network`, `unauthorized`,
   `server_error`, `not_found`, `forbidden`, `invalid_code`, `not_for_sale`. API dùng một mã `invalid_code` cho mã sai, hết hạn hoặc hết lượt, để không lộ
   email nào đang có mã. Câu lỗi lấy từ
   bảng `ERR`.
6. **Đăng nhập.** Email và mã 6 số do app Mac cấp, gửi `POST /api/login`. Lỗi đăng nhập hiện trong form
   (`loginFormHTML`), không lên banner chung.
7. **Không đưa vào bản thật** nút "Demo" và bảng điều khiển demo, trang `#/kitchen` và trang `#/spec`.

Bảng sau cho biết mỗi trang thật lấy phần nào trong prototype:

| Trang thật | Hàm trong prototype |
|---|---|
| `web/login.html` + `login.js` | `renderLogin`, `loginFormHTML`, `codeBoxesHTML`, `fillCode`, `submitLogin`, `letters`, `infoTip` |
| Mọi trang đã đăng nhập (`session.js`) | `topbarHTML`, `navHTML`, `refreshNav`, `toggleMenu`, `updateBrandSparrow`, `signOut`, `showBanner` |
| `web/index.html` + `store.js` (Cửa hàng) | `renderStore`, `storeBodyHTML`, `dirChipsHTML`, `storeCardHTML`, `kindsHTML`, `priceHTML`, `packActionHTML`, `getErrHTML`, `acquire` |
| `web/pack.html` + `pack.js` (Trang gói) | `renderPackPage`, `packPageHTML`, `packActRowHTML`, `sampleRowHTML`, `packNotFoundHTML`, `acquire` |
| `web/library.html` + `library.js` (Thư viện) | `renderLibrary`, `loadLibrary`, `syncTimezone`, `statsHTML`, `sendHTML`, `intervalBody`, `packCardHTML`, `libEmptyHTML`, `recentHTML`, `knownHTML`, `wordRowHTML`, `markKnown`, `unmarkKnown` |
| `web/admin.html` + `admin.js` (Quản trị) | `adminShell`, `adminTabs`, `renderUsers`, `usersTableHTML`, `forbiddenHTML`, `renderPacks`, `packsTableHTML`, `descCellHTML`, `priceCellHTML`, `editPack` |

## 3. Nguyên tắc

1. **Ít chữ, một điểm nhìn.** Mỗi khu vực chỉ có một tiêu đề và một việc chính. Ngoài phần đầu trang không
   có đoạn giới thiệu nào. Câu giải thích nằm trong nút "i" (component `infoTip`). Khi một con số nói được
   điều cần nói thì dùng con số thay cho câu.
2. **Phản hồi tức thì.** Mọi thao tác ghi đổi giao diện ngay, rồi mới hiện trạng thái lưu (mục 7). Không có
   nút "Lưu" chung.
3. **Chuyển động có nghĩa và tự dừng.** Mỗi chuyển động trả lời một thao tác, con trỏ hoặc vị trí cuộn, rồi
   đứng yên. Không chuyển động nào tự lặp. Ngoại lệ duy nhất là khung xương lúc tải, chỉ chạy trong lúc chờ
   dữ liệu.
4. **Web là cửa hàng gói, không phải bản sao của app Mac.** Web cho xem và lấy gói, bật tắt gói, chỉnh việc
   gửi thẻ và quản lý từ đã thuộc. Không dựng lại trên web việc hiển thị thẻ, lịch sử thông báo hay chi tiết
   thẻ.
5. **Một gói, một việc.** Mỗi thẻ gói và trang gói chỉ có một nút: "Lấy gói", "Đã có" hoặc "Sắp mở bán".
6. **Sẻ dẫn đường.** Sẻ xuất hiện ở lời chào, khi trống, khi tải, khi lỗi và khi vừa lấy gói. Sẻ không nói gì.
7. **Nền sống theo giờ.** Nền dùng bảng màu của khung giờ hiện tại, theo đúng quy tắc của app Mac.
8. **Reduce Motion tắt hết.** Khi `prefers-reduced-motion: reduce` bật, mọi chuyển động trượt, rung, bay,
   nảy và theo cuộn đều bỏ. Chỉ còn đổi màu và mờ dần ngắn. Giao diện vẫn dùng được đầy đủ.
9. **Ai cũng dùng được.** Dùng được hoàn toàn bằng bàn phím, focus luôn nhìn thấy được, chữ đạt tương phản WCAG AA
   trên cả năm bảng màu ở cả sáng lẫn tối, và không cuộn ngang ở chiều rộng 360 px.

## 4. Viết chữ

- **Tiêu đề khu vực:** từ một đến ba từ, ví dụ "Cửa hàng", "Gói của bạn", "Từ của bạn", "Mục mẫu".
- **Nhãn nút:** từ một đến ba từ, bắt đầu bằng động từ, ví dụ "Lấy gói", "Đăng nhập", "Thêm gói",
  "Thử lại". Nút chỉ có biểu tượng phải có `aria-label` và tooltip.
- **Trạng thái:** từ một đến ba từ, ví dụ "Đang bật", "Tạm dừng", "Đã có", "Miễn phí", "Chưa có gói nào".
- **Giải thích:** tối đa một câu, đặt trong tooltip của nút "i". Không đặt dưới tiêu đề.
- **Diễn giải bằng số:** "≈ 24 thẻ mỗi ngày", "Hàng chờ 2.996", "Từ 2.640 · Cụm từ 220".
- **Giá:** "Miễn phí" khi `price_vnd` là 0, còn lại "49.000 ₫" (dấu chấm ngăn nghìn, ký hiệu ₫ sau số).
- **Lỗi:** nói chuyện gì xảy ra và một việc cần làm, kèm nút làm việc đó, ví dụ "Mất kết nối mạng." và
  "Thử kết nối lại". Câu lỗi lấy từ bảng `ERR` trong prototype.
- **Trạng thái rỗng:** một dòng đậm và một dòng ngắn chỉ việc tiếp theo, kèm Sẻ, ví dụ "Chưa có gói nào" và
  "Lấy một gói ở Cửa hàng để Mac bắt đầu nhận thẻ."
- Không lặp một thông tin ở hai chỗ trên cùng màn hình. Chừa chỗ cho chuỗi dài hơn khoảng 30%.

Chữ cho các trạng thái của bản marketplace:

| Chỗ | Chữ |
|---|---|
| Gợi ý dưới ô mã | "Mở What's up trên Mac → Mã đăng nhập web", tooltip "Mã có 6 số, dùng một lần trong 5 phút. Nhập sai 5 lần thì lấy mã mới trên Mac." |
| Mã sai, hết hạn hoặc hết lượt (`invalid_code`) | "Mã không đúng, đã hết hạn hoặc đã sai quá 5 lần. Xem mã đang hiện trên Mac hoặc lấy mã mới." |
| Email không phải gmail | "Email phải là một địa chỉ gmail." |
| Đăng nhập lúc mất mạng | "Không kết nối được tới máy chủ." và nút "Thử lại" |
| Nút của gói | "Lấy gói" (miễn phí, chưa có), "Đã có" (mở Thư viện), "Sắp mở bán" (có giá, tắt) |
| Lấy gói xong | Toast "Đã thêm “<tên gói>” vào Thư viện" |
| Lấy gói lỗi | "Chưa lấy được gói: <câu lỗi>" và nút "Thử lại"; với `not_for_sale`: "Gói này chưa mở bán.", không có nút |
| Cửa hàng rỗng | "Chưa có gói nào được phát hành" / "Gói mới sẽ hiện ở đây." |
| Trang gói không tìm thấy | "Không tìm thấy gói" / "Gói này chưa phát hành hoặc đường dẫn bị sai." và nút "Về Cửa hàng" |
| Trang gói thiếu nội dung | "Chưa có mục mẫu", "Chưa ghi nguồn." |
| Thư viện rỗng | "Chưa có gói nào" / "Lấy một gói ở Cửa hàng để Mac bắt đầu nhận thẻ." và nút "Tới Cửa hàng" |
| Từ gần đây rỗng | "Chưa có thẻ nào" / "Thẻ Mac nhận trong 7 ngày qua sẽ hiện ở đây." |
| Hàng số Thư viện | "48 thẻ mỗi ngày", "2 gói đang bật", "Hàng chờ 2.996", "4 đã thuộc"; cảnh báo "Đang tạm dừng", "Chưa bật gói nào", "Chưa có gói nào" |
| Gợi ý giá (quản trị) | "Hiện “Miễn phí”" hoặc "29.000 ₫, hiện “Sắp mở bán”"; giá sai: "Giá là số nguyên từ 0." |
| Không phải admin | "Không có quyền" và nút "Về Cửa hàng" |

## 5. Bản sắc

- **Tên:** "What's up". Lời chào chọn ngẫu nhiên mỗi lần mở trang: "What's up!", "Yo!", "Ê!", "Hey!".
- **Sẻ:** nhân vật của What's up, một chú chim sẻ tròn, đặc, có chi tiết khoét rỗng (mắt, cánh, vòng quanh
  chấm). Sẻ thay Peek theo quyết định của chủ dự án ngày 2026-12-07, giống app Mac (plan
  [sparrow-icon](../plans/261207-0320-sparrow-icon/plan.md)).
  - **Hình:** lưới 24 × 24, toạ độ theo bảng "Geometry" ở
    [phase 1 của plan đó](../plans/261207-0320-sparrow-icon/phase-01-sparrow-model.md). Khi app Mac đã có
    `Theme/SparrowGeometry.swift` thì file đó là nguồn chuẩn; nếu hai bên lệch nhau thì theo app Mac.
  - **Cách vẽ trên web:** hàm `sparrow(state, cls, label)` trong prototype dựng một SVG dùng mask. Bên trong
    mask, phần trắng hiện con chim, phần đen khoét các chi tiết. Cả con chim tô bằng `currentColor`, nên tự
    theo màu chữ (`--ink`) ở cả sáng lẫn tối.
  - **Trạng thái:** có sáu, mỗi trạng thái có nhãn cho trình đọc màn hình. Mỗi lần đổi trạng thái chạy đúng
    một animation, dài tối đa 2 giây (`setSparrow`):

  | Trạng thái | Nhãn | Dáng nghỉ | Animation khi đổi | Dùng khi |
  |---|---|---|---|---|
  | `idle` | Sẻ đang chờ | Mắt mở | Chớp mắt (300 ms) | Bình thường; tự chớp mắt mỗi 2 đến 3 phút |
  | `new` | Sẻ: có tin mới | Mắt cười, có chấm | Nhảy hai nhịp, hai vạch hót hiện rồi tắt, chấm bật ra (1,7 s) | Vừa lấy gói (Sẻ ở logo), vừa đăng nhập |
  | `unread` | Sẻ: còn chưa đọc | Mắt cười, có chấm | Chấm bật ra (450 ms) | Tìm không thấy kết quả |
  | `quiet` | Sẻ: đang yên lặng | Hạ mình, mắt nhắm, có chữ z | Hạ xuống, chữ z trôi lên (1,2 s) | Đã tắt "Gửi thẻ" |
  | `offline` | Sẻ: mất kết nối | Mờ một nửa, mắt nhắm | Quay nhìn trái rồi quay lại, sau đó mờ đi (1,4 s) | Banner mất mạng, đăng nhập lúc mất mạng |
  | `attention` | Sẻ: cần xử lý | Mắt tròn to, có dấu "!" | Lắc ±10° quanh chân, dấu "!" bật ra (700 ms) | Hết phiên, mã sai hoặc hết hạn, trạng thái rỗng cần làm gì đó, không tìm thấy gói |

- **Năm bảng màu:** Sương sớm (`mist`), Trà xanh (`matcha`), Biển lặng (`ocean`), Hoàng hôn dịu (`dusty`),
  Oải hương (`lavender`). Mã màu lấy từ `Theme/Palette.swift` và đã có sẵn trong `tokens.css`.
- **Lịch bảng màu:** theo `Theme/PaletteSchedule.swift` của app Mac. Có năm khung giờ bắt đầu lúc 05, 09, 13,
  17 và 20 giờ. Mỗi ngày năm bảng màu được xáo theo hạt giống `năm*10000 + tháng*100 + ngày` (SplitMix64 và
  Fisher–Yates). Trước 05 giờ dùng bảng của khung tối hôm trước. Bản web là các hàm `paletteOrder` và
  `paletteAt` trong prototype. Khi sang khung giờ mới, màu chuyển trong 2,4 giây.
- **Nền Aurora:** ba đốm màu mờ (`.aurora i`) lấy từ `--a1`, `--a2`, `--a3` trên một lớp cố định phía sau
  trang.
- **Cửa hàng không phải một shop chung chung:** giữ Sẻ, bảng màu theo giờ và nền Aurora; thẻ gói dùng chung
  hình với thẻ gói trong Thư viện; gói đã có sáng lên như gói đang bật.
- **Cấm:** tông san hô và đào, gradient rực, font tải từ web, và hình Peek cũ. Chỉ dùng font hệ thống.

## 6. Token

Toàn bộ token nằm trong [tokens.css](design/web/tokens.css). Bảng dưới là tóm tắt; trang `#/spec` của
prototype liệt kê đủ.

| Nhóm | Token |
|---|---|
| Khoảng cách | `--sp-1` 4 · `--sp-2` 8 · `--sp-3` 12 · `--sp-4` 16 · `--sp-5` 24 · `--sp-6` 32 · `--sp-7` 48 px |
| Bo góc | `--r-s` 8 · `--r-m` 12 · `--r-l` 18 · `--r-xl` 24 px · `--r-pill` |
| Chữ | `--font` (hệ thống), `--font-round` (tiêu đề, số lớn), `--font-mono` (lệnh CLI); `--fs-xs` 12,5 · `--fs-s` 14 · `--fs-m` 16 · `--fs-l` 19 · `--fs-xl` 26 px · `--fs-xxl` · `--fs-word` |
| Màu theo vai trò | `--ink` chữ chính, `--mute` chữ phụ, `--base` nền, `--surf` / `--surf-2` / `--surf-solid` mặt thẻ, `--line` / `--line-strong` viền, `--hover` / `--press`, `--focus` / `--focus-halo`, `--ok` / `--err` / `--warn` và nền `-bg` tương ứng |
| Bảng màu | `--a1`, `--a2`, `--a3` (tự lấy bản sáng `--l*` hay tối `--d*`) |
| Bóng | `--shadow-1` (thẻ), `--shadow-2` (nổi, menu, hover) |
| Thời lượng | `--dur-instant` 120 · `--dur-xs` 150 · `--dur-s` 220 · `--dur-m` 320 · `--dur-l` 400 · `--dur-count` 600 · `--dur-flight` 420 · `--dur-bird` 1200 · `--dur-palette` 2400 ms |
| Easing | `--ease-out` (vào, phần lớn chuyển động), `--ease-in` (ra), `--ease-in-out` (bay, đổi màu), `--ease-bird` (Sẻ, có nảy nhẹ) |

Quy tắc:

- Chữ trên nền màu luôn dùng `--ink` hoặc `--mute`. Hai cặp này đã được kiểm đạt AA trên cả mười nền (bảng
  tương phản ở `#/spec`). Một tổ hợp chữ và nền mới phải được thêm vào bảng đó và phải đạt.
- Giao diện sáng hay tối theo `prefers-color-scheme`, gắn vào `<html class="dark">`. Bảng màu gắn vào
  `<html class="pal-…">`. Reduce Motion gắn vào `<html class="rm">`, đặt từ media query.

## 7. Tương tác và trạng thái

- **Lưu tức thì:** dùng mẫu `commit({key, apply, revert, call, done})`. Giao diện đổi ngay (`apply`), sau đó
  nhãn lưu cạnh điều khiển đi qua ba trạng thái:
  - Đang lưu: vòng xoay.
  - Đã lưu: dấu tick, tự mờ sau 1,8 giây.
  - Lỗi: trả về giá trị cũ (`revert`), nền chớp màu lỗi, có nút "Thử lại".

  Nhãn lưu có `role="status"`. Kết quả còn được đọc qua vùng `aria-live` chung (`#sr-live`).
- **Lấy gói** cũng là lưu tức thì: nút đổi thành "Đã có" ngay, nhãn lưu nằm ở hàng số mục của thẻ (cạnh giá ở
  trang gói). Khi lỗi, thẻ trở lại "Lấy gói" và chỉ còn một dòng lỗi có "Thử lại" (`getErrHTML`); nhãn lưu
  không hiện thêm lần nữa.
- **Sửa tại ô (quản trị):** mô tả và giá lưu khi rời ô (sự kiện `change`) qua `commit`; nhãn lưu nằm ngay dưới
  ô. Giá không phải số nguyên từ 0 thì báo ngay dưới ô (`aria-invalid`) và không gửi.
- **Ô mã đăng nhập:** sáu ô, mỗi ô một số. Gõ một số thì sang ô kế; Backspace ở ô trống thì xoá ô trước; phím
  mũi tên đi giữa các ô. Dán hoặc tự điền mã (`autocomplete="one-time-code"`) thì điền đủ sáu ô. Đủ sáu số
  thì tự gửi. Mã sai: xoá sáu ô, viền đỏ, Sẻ `attention`, focus về ô đầu.
- **Toast:** dùng cho việc vừa xong mà hoàn tác được, ví dụ "đã thuộc" hay bỏ đánh dấu, và để báo đã lấy gói.
  - Toast sống 4,2 giây và có thanh đếm ngược. Rê chuột hoặc focus vào thì dừng đếm.
  - Có nút "Hoàn tác" khi hoàn tác được, và Ctrl Z cũng hoàn tác.
  - Hiện tối đa ba toast cùng lúc.
- **Banner:** chỉ dùng cho lỗi chung, đặt ở đầu trang và có `role="alert"`.
  - Mất mạng: Sẻ `offline`, nút "Thử kết nối lại".
  - Hết phiên: Sẻ `attention`, nút "Đăng nhập lại", kèm câu báo cài đặt vẫn còn nguyên.
- **Đang tải:** dùng khung xương (`.sk`) đúng hình của nội dung. Nút đang chạy thì đổi chữ ("Đang kiểm tra…")
  và bị khoá.
- **Bỏ đánh dấu:** từ quay lại hàng chờ; nếu Mac nhận từ đó trong 7 ngày qua thì từ cũng quay lại "Gần đây".

## 8. Chuyển động

Đặc tả đầy đủ gồm tác nhân, thời lượng, easing và bản Reduce Motion của từng chuyển động nằm ở mảng `MOTION`
và trang `#/spec` của prototype. Dưới đây là bốn nhóm cùng các thông số phải giữ.

**Phản hồi thao tác** (150 đến 420 ms):

- Lấy gói: đầu thẻ gói (cờ và tên) thu nhỏ bay vào mục "Thư viện" trên thanh trên cùng trong `--dur-flight`
  (`flyRow`); thẻ sáng lên (`.pack.lit`); số gói cạnh "Thư viện" cuộn (`rollText`); khi bay xong, Sẻ ở logo
  chuyển `new`.
- Mã sai: sáu ô lắc ngang ±6 px một lần trong 420 ms (`.code.shake`).
- Dòng bay từ "Gần đây" sang "Đã thuộc" trong `--dur-flight`.
- Số đổi bằng cách cuộn số (`rollText`, 340 ms) hoặc đếm dần (`countTo`, `--dur-count`).
- Nền chọn của nhóm tab (`.seg .ind`) trượt sang lựa chọn mới trong `--dur-m`.
- Gợn sóng khi bấm nút kéo dài 560 ms. Công tắc trượt núm trong `--dur-s`.
- Chuyển trang dùng View Transitions; trình duyệt không hỗ trợ thì dùng class `#app.enter`.

**Theo con trỏ** (chỉ với chuột, `pointer: fine`):

- Vòng con trỏ (nội suy 0,3 mỗi khung hình) và quầng sáng (0,08).
- Đèn rọi `.spot` trên thẻ gói và dòng từ.
- Nút chính hút theo con trỏ (`data-magnetic`: "Đăng nhập", "Lấy gói"), lệch theo 18% khoảng cách ngang và
  28% khoảng cách dọc.
- Mắt Sẻ nhìn theo con trỏ, lệch tối đa 0,7 đơn vị ngang và 0,5 đơn vị dọc trên lưới 24.

**Theo cuộn** (trang Thư viện, `.me`). Các giá trị đi theo đúng vị trí cuộn, nên cuộn ngược lại thì hiệu ứng
chạy ngược. Hàm `scrubScroll` ghi hai biến CSS trong `requestAnimationFrame`:

- `--x` cho phần đầu trang: bắt đầu tăng khi phần đầu đã cuộn được 15% chiều cao của nó, và đạt 1 sau thêm
  60% nữa.
- `--p` cho từng khu vực và từng dòng: bằng 0 khi mép trên ở đáy màn hình. Khu vực đạt 1 khi mép trên lên tới
  60% màn hình tính từ dưới; dòng đạt 1 khi lên tới 22%.
- Gần cuối trang, nếu không cuộn tới được mốc đó, giá trị đạt 1 tại điểm cuộn xa nhất, nên không phần nào bị
  kẹt ở giữa chừng.

| Hiệu ứng | Thông số |
|---|---|
| Lời chào trôi lên | Sẻ và lời chào lên 140 px và mờ dần |
| Tiêu đề khu vực | Trượt từ trái 90 px, giãn chữ 0,25em thu về 0, hiện dần; xong ở 55% quãng của khu vực |
| Thẻ gói xoè | Bay lên 160 px, xoay `(i − 1) × 7°`, thu 14%; thẻ sau trễ hơn thẻ trước 0,25 |
| Khung dựng lên | Ngả 26° rồi dựng thẳng, nhô lên 90 px, thu 10% |
| Dòng trượt vào | Dòng từ vào từ trái 56 px |
| Nền Aurora | Ba đốm trôi ngang tới 260 px và phình, co trong khoảng 0,85 đến 1,5 lần theo tiến độ cuộn |
| Thanh tiến độ và thanh trên cùng | Vạch tiến độ `--sp`; thanh trên cùng mờ kính khi đã cuộn quá 8 px |

**Sẻ và bảng màu:** đổi trạng thái Sẻ theo bảng ở mục 5 (tối đa 2 giây). Chớp mắt dài 300 ms, mỗi 2
đến 3 phút. Đổi bảng màu mất 2,4 giây.

**Quy tắc kỹ thuật:**

- Chỉ tạo chuyển động bằng `transform`, `translate`, `scale`, `rotate`, `opacity` hoặc `filter`. Không đổi
  kích thước hay vị trí bố cục theo từng khung hình. Riêng `letter-spacing` của tiêu đề là ngoại lệ đã duyệt.
- Mọi listener cuộn và con trỏ đặt `passive`. Mỗi khung hình đọc vị trí trong một `requestAnimationFrame`.
- Phần tử theo cuộn không được có `transition` trên cùng thuộc tính, vì như thế sẽ trễ so với tay cuộn. Nếu
  phần tử đã có chuyển động hiện dần trên `transform`, đặt hiệu ứng cuộn lên phần tử con hoặc dùng thuộc tính
  riêng (`translate`, `filter`).
- Reduce Motion: CSS `html.rm` ép `--p: 1` và `--x: 0`, ẩn vòng con trỏ và quầng sáng, bỏ hút, gợn, rung ô mã
  và bay. JavaScript kiểm `reduced()` trước khi chạy bất kỳ chuyển động nào.

## 9. Bố cục

- **Khung trang:** `.wrap` rộng tối đa 1180 px, lề ngang `max(16px, 4vw)`.
- **Thanh trên cùng** (mọi trang đã đăng nhập):
  - Gồm logo Sẻ kèm chữ "What's up" (về Cửa hàng), nhóm liên kết "Cửa hàng", "Thư viện" kèm số gói đã có,
    "Quản trị" (chỉ admin), và avatar. Trang đang mở có `aria-current="page"` và nền `--ink`.
  - Avatar mở menu chứa email và "Đăng xuất". Escape hoặc bấm ra ngoài thì đóng menu.
  - Ở chiều rộng 640 px trở xuống, nhóm liên kết xuống hàng thứ hai.
- **Đăng nhập:** giữa trang; Sẻ, lời chào hiện từng chữ, một dòng mô tả, rồi một khung có ô email, sáu ô mã,
  dòng gợi ý có nút "i", dòng lỗi (khi có) và nút "Đăng nhập".
- **Cửa hàng:** phần đầu có Sẻ, tiêu đề "Cửa hàng" và nhóm chip lọc theo hướng ("Tất cả", "EN → VI", …). Dưới
  là lưới thẻ gói, mỗi thẻ rộng tối thiểu 250 px; nút và giá luôn nằm ở đáy thẻ (`.pack .foot`).
- **Trang gói:** liên kết "Cửa hàng" để quay lại; một khung đầu gồm cờ, tên, hướng, giá và nút, rồi mô tả và
  hàng số (tổng số mục và số mục theo loại); dưới là hai khung "Mục mẫu" (tối đa sáu) và "Nguồn và giấy phép".
- **Thư viện** có ba khu vực, mỗi khu vực một `section.scene`:
  1. **Phần đầu:** Sẻ và lời chào; hàng số; hai ô cài đặt cạnh nhau: Gửi thẻ, Nhịp gửi.
  2. **Gói của bạn:** lưới thẻ gói đã có, kèm nút "Thêm gói" về Cửa hàng. Rỗng thì hiện "Chưa có gói nào".
  3. **Từ của bạn:** một khung có hai tab "Gần đây" và "Đã thuộc" kèm số đếm. Ô tìm chỉ hiện ở tab "Đã thuộc".
- **Quản trị:** hai tab "Người dùng" và "Gói". Bảng có sắp xếp và tìm kiếm. Ở 720 px trở xuống, bảng chuyển
  thành thẻ và có thanh sắp xếp.
- **Điểm gãy:**
  - 900 px: hai khung cạnh nhau (`.grid2`: ô cài đặt ở Thư viện, hai khung ở Trang gói) về một cột.
  - 720 px: bảng quản trị thành thẻ.
  - 640 px: thanh trên cùng xuống hai hàng.
  - 520 px: khung thu nhỏ lề trong.
  - 360 px: chiều rộng nhỏ nhất phải dùng được, không cuộn ngang.
- **Tooltip** chỉ tạo bong bóng khi đang hiện, và tự dịch vào trong nếu nằm sát mép màn hình
  (`placeTip`).

## 10. Mười bốn component

Mỗi component có đủ trạng thái: mặc định, hover, focus, đang tải, rỗng, lỗi, tắt, sáng và tối. Trang
`#/kitchen` của prototype bày sẵn từng ô một; trạng thái nào không áp dụng thì ô đó ghi lý do.

| # | Component | Trong prototype | Điểm phải giữ |
|---|---|---|---|
| 1 | Đăng nhập bằng mã | `renderLogin`, `loginFormHTML`, `codeBoxesHTML` (class `.code`) | Email và sáu ô mã; dán điền đủ sáu ô, số thứ sáu tự gửi; gợi ý một dòng có `infoTip`; lỗi mã sai, mã hết hạn hoặc hết lượt, mất mạng, email không phải gmail. |
| 2 | Thanh trên cùng | `topbarHTML`, `navHTML` (`.tlink[aria-current]`) | "Quản trị" chỉ hiện với admin; số gói đã có cạnh "Thư viện"; menu avatar có "Đăng xuất". |
| 3 | Lưu, toast, banner | `saveHTML`, `toast`, `showBanner` | Mục 7. |
| 4 | Gửi thẻ | `sendHTML` | Công tắc lớn kèm chữ trạng thái; tắt thì Sẻ `quiet`. |
| 5 | Nhịp gửi | `intervalBody` | Thanh trượt 5 đến 1440 phút, bong bóng giá trị, bốn mốc, câu "≈ N thẻ mỗi ngày". |
| 6 | Thẻ gói trong Thư viện | `packCardHTML` | Nhãn "Đã có", công tắc gửi thẻ từ gói, số mục; tên gói mở trang gói. |
| 7 | Từ gần đây | `recentHTML`, `wordRowHTML` | Nút "Đã thuộc" dạng biểu tượng, dòng bay sang tab kia, có Hoàn tác. |
| 8 | Từ đã thuộc | `knownHTML` | Tìm kiếm, "Bỏ đánh dấu", rỗng có Sẻ. |
| 9 | Thẻ gói trong Cửa hàng | `storeCardHTML`, `kindsHTML`, `priceHTML`, `packActionHTML` (`.pack .foot`, `.counts .c`) | Tên, hướng, số mục, số mục theo loại, giá và đúng một nút; lấy gói thì bay vào Thư viện và Sẻ `new`. |
| 10 | Lọc theo hướng | `dirChipsHTML` | Chip một lựa chọn (`role="radio"`), phím mũi tên; mỗi hướng là một cặp gốc → đích có ít nhất một gói. |
| 11 | Trang gói | `packPageHTML`, `sampleRowHTML` | Mô tả, số mục theo loại, tối đa sáu mục mẫu (từ, phiên âm hoặc loại, một nghĩa cho mỗi ngôn ngữ đích), nguồn và giấy phép, cùng nút như thẻ. |
| 12 | Hàng số Thư viện | `statsHTML` | Thẻ mỗi ngày, gói đang bật, hàng chờ (tooltip số ngày còn đủ), đã thuộc; cảnh báo khi tạm dừng, chưa bật gói, chưa có gói. |
| 13 | Bảng người dùng | `usersTableHTML`, `forbiddenHTML` | Email, ngày tạo, số máy Mac, "Gói đã có", thẻ gần nhất; sắp xếp, tìm, "Không có quyền". |
| 14 | Bảng gói (quản trị) | `packsTableHTML`, `descCellHTML`, `priceCellHTML` (`.input.cell`) | Tên, trạng thái, hướng, số mục; mô tả và giá sửa tại ô với ba trạng thái lưu; không có cột làm giàu. |

Class mới của bản marketplace, mỗi class có đủ trạng thái trong `#/kitchen`: `.code` (ô mã: mặc định, hover,
focus, tắt, `aria-invalid`, `.shake`), `.tlink[aria-current="page"]` (mục đang mở), `.pack .foot` (đáy thẻ gói),
`.input.cell` (ô sửa trong bảng; hover, focus, tắt, `aria-invalid` lấy từ `.input`). `.flag`, `.langline` và
`a.rowlink` nay dùng được ngoài thẻ gói và bảng.

## 11. Kiểm tra trước khi xong một trang

- [ ] Không có mã màu, khoảng cách hay thời lượng viết thẳng ngoài token.
- [ ] Mọi thao tác ghi có đủ ba trạng thái lưu, và lỗi trả về giá trị cũ kèm "Thử lại".
- [ ] Dữ liệu từ server chỉ được đưa vào trang qua `textContent`.
- [ ] Đi được toàn trang bằng bàn phím: nhóm chip, ô mã và tab dùng phím mũi tên, Escape đóng menu, focus luôn
      nhìn thấy được.
- [ ] Bật Reduce Motion của hệ thống: không còn chuyển động trượt, rung, bay hay theo cuộn.
- [ ] Ở chiều rộng 360 px không có cuộn ngang, và thanh trên cùng không chồng chữ.
- [ ] Kiểm sáng và tối, ít nhất với bảng màu sáng nhất và tối nhất.
- [ ] Console không có lỗi.

## 12. Việc chưa chốt

- Tên gói, mô tả, nguồn và giấy phép trong prototype là dữ liệu tạm. Nội dung thật lấy từ gói chủ dự án nhập
  ([pack-import-format.md](pack-import-format.md)).
- Ticket gắn mỗi khung giờ với một tên bảng màu cố định. Bộ design này theo app Mac (xáo bảng màu mỗi ngày) để
  web và Mac luôn cùng màu. Nếu chủ dự án muốn gắn cố định thì phải đổi cả `PaletteSchedule.swift`.
