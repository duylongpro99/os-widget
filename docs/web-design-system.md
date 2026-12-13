# Bộ design web app What's up

Cập nhật: 2026-12-07. Trạng thái: **đã chốt**. Chủ dự án duyệt bản prototype v2 ngày 2026-12-07.
Mọi trang web app đều phải theo tài liệu này: trang người dùng, liên kết và quản trị trong
[multi-user-web-app phase 4](../plans/261202-1503-multi-user-web-app/phase-04-web-app.md), và trang quản trị
pipeline trong [enrichment-pipeline phase 8](../plans/261202-1505-enrichment-pipeline/phase-08-web-admin-and-end-to-end.md).
Yêu cầu gốc nằm ở [ticket thiết kế](tickets/web-app-prototype-design.md).

## 1. Bộ design gồm gì

| File | Vai trò |
|---|---|
| [design/web/tokens.css](design/web/tokens.css) | Nguồn chuẩn duy nhất cho màu (năm bảng màu, sáng và tối), khoảng cách, bo góc, cỡ chữ, đổ bóng, thời lượng và easing. |
| [design/web/prototype.html](design/web/prototype.html) | Prototype chuẩn, mở thẳng bằng trình duyệt. Là nguồn tham chiếu cho hình, chữ, trạng thái và chuyển động. Có trang `#/kitchen` (18 component, mọi trạng thái) và `#/spec` (token, đặc tả chuyển động, bảng tương phản). |
| [design/web/mock-data.js](design/web/mock-data.js) | Dữ liệu giả và API giả của prototype, cùng dạng với API thật (`{error: "<mã>"}` khi lỗi). |
| Tài liệu này | Các quy tắc phải giữ khi dựng trang thật, và chỉ chỗ lấy từng phần trong prototype. |

Khi tài liệu này và prototype nói khác nhau, theo tài liệu này rồi sửa prototype cho khớp. Các file
`plans/reports/design-2612*-web-app-prototype-*.html` chỉ là lịch sử, không dùng để tham chiếu.

## 2. Cách dùng khi làm plan

1. **Token.** Chép nguyên `tokens.css` lên đầu `web/assets/app.css`, hoặc nạp nó trước `app.css`. Màu,
   khoảng cách, bo góc, thời lượng và easing chỉ được đặt bằng token. Không viết mã màu hex ở ngoài file token.
2. **CSS component.** Lấy CSS của component từ khối `<style>` trong prototype, giữ nguyên tên class. Các
   khối CSS có tiêu đề theo nhóm (BUTTONS, FIELDS, SWITCH; SURFACES; …).
3. **Chuyển động.** Lấy khối JavaScript "MOTION LAYER" và các hàm `commit`, `toast`, `showBanner`,
   `sparrow`, `setSparrow`, `rollText`, `countTo`, `flyRow`, `scrubScroll`. Giữ đúng thông số ở mục 8.
4. **Không chép cách render.** Prototype dựng giao diện bằng chuỗi `innerHTML` cho nhanh. Trang thật phải
   dựng bằng DOM API và `textContent` cho mọi dữ liệu từ server: tên từ, tên máy, email, nguồn gói (phase 4,
   bước 5). Các hàm `…HTML()` trong prototype chỉ là bản mẫu về cấu trúc và class.
5. **API.** Thay `WhatsUpMock.request(method, path, body)` bằng `api(path, init)` trong
   `web/assets/session.js`. Mã lỗi giữ nguyên: `network`, `unauthorized`, `server_error`, `not_found`,
   `forbidden`.
6. **Đăng nhập.** Thay nút Google giả (`clerkHTML`) bằng `Clerk.mountSignIn(el)`. Chỉ giữ phần bao quanh:
   Sẻ, lời chào và nền.
7. **Không đưa vào bản thật** nút "Demo" và bảng điều khiển demo, trang `#/kitchen` và trang `#/spec`.

Bảng sau cho biết mỗi trang thật lấy phần nào trong prototype:

| Trang thật | Hàm trong prototype |
|---|---|
| `web/index.html` + `user.js` | `renderMe`, `topbarHTML`, `scenesNavHTML`, `renderPreview`, `sendHTML`, `intervalBody`, `langsHTML`, `packCardHTML`, `recentHTML`, `knownHTML`, `devicesHTML`, `statsHTML` |
| Màn đăng nhập (mọi trang) | `renderLogin` |
| `web/link.html` + `link.js` | `renderLink`, `linkBodyHTML`, `linkStepsHTML` |
| `web/admin.html` + `admin.js` | `renderUsers`, `usersTableHTML`, `forbiddenHTML`, `packsTableHTML` |
| `web/admin-pipeline.html` (plan pipeline) | `renderPacks`, `createFormHTML`, `renderPack`, `packPageHTML`, `addWordsHTML`, `tallyHTML`, `stepsHTML`, `stepHTML`, `csvHTML`, `renderProviders`, `meterHTML` |

## 3. Nguyên tắc

1. **Ít chữ, một điểm nhìn.** Mỗi khu vực chỉ có một tiêu đề và một việc chính. Ngoài phần đầu trang không
   có đoạn giới thiệu nào. Câu giải thích nằm trong nút "i" (component `infoTip`). Khi một con số nói được
   điều cần nói thì dùng con số thay cho câu.
2. **Phản hồi tức thì.** Mọi thao tác ghi đổi giao diện ngay, rồi mới hiện trạng thái lưu (mục 7). Không có
   nút "Lưu" chung.
3. **Chuyển động có nghĩa và tự dừng.** Mỗi chuyển động trả lời một thao tác, con trỏ hoặc vị trí cuộn, rồi
   đứng yên. Không chuyển động nào tự lặp. Ngoại lệ duy nhất là khung xương lúc tải, chỉ chạy trong lúc chờ
   dữ liệu.
4. **Web là phần mở rộng của app Mac, không phải bản sao.** Không dựng lại trên web việc hiển thị thẻ, lịch sử
   thông báo hay chi tiết thẻ. Thẻ xem trước chỉ cho thấy hệ quả của một thay đổi cài đặt.
5. **Sẻ dẫn đường.** Sẻ xuất hiện ở lời chào, khi trống, khi tải, khi lỗi và khi liên kết thành công.
   Sẻ không nói gì.
6. **Nền sống theo giờ.** Nền dùng bảng màu của khung giờ hiện tại, theo đúng quy tắc của app Mac.
7. **Reduce Motion tắt hết.** Khi `prefers-reduced-motion: reduce` bật, mọi chuyển động trượt, nghiêng, bay,
   nảy và theo cuộn đều bỏ. Chỉ còn đổi màu và mờ dần ngắn. Giao diện vẫn dùng được đầy đủ.
8. **Ai cũng dùng được.** Dùng được hoàn toàn bằng bàn phím, focus luôn nhìn thấy được, chữ đạt tương phản WCAG AA
   trên cả năm bảng màu ở cả sáng lẫn tối, và không cuộn ngang ở chiều rộng 360 px.

## 4. Viết chữ

- **Tiêu đề khu vực:** từ một đến ba từ, ví dụ "Gói ngôn ngữ", "Từ của bạn", "Máy Mac".
- **Nhãn nút:** từ một đến ba từ, bắt đầu bằng động từ, ví dụ "Liên kết", "Huỷ liên kết", "Thêm 12 từ",
  "Xuất CSV". Nút chỉ có biểu tượng phải có `aria-label` và tooltip.
- **Trạng thái:** từ một đến ba từ, ví dụ "Đang bật", "Tạm dừng", "Xong", "Chờ hạn mức", "Chưa có từ".
- **Giải thích:** tối đa một câu, đặt trong tooltip của nút "i". Không đặt dưới tiêu đề.
- **Diễn giải bằng số:** "≈ 24 thẻ mỗi ngày", "Thẻ tiếp 11:30", "Dùng 5 phút trước".
- **Lỗi:** nói chuyện gì xảy ra và một việc cần làm, kèm nút làm việc đó, ví dụ "Mất kết nối mạng." và
  "Thử kết nối lại". Câu lỗi lấy từ bảng `ERR` trong prototype.
- **Trạng thái rỗng:** một dòng đậm và một dòng ngắn chỉ việc tiếp theo, kèm Sẻ, ví dụ "Chưa bật gói nào" và
  "Bật một gói bên dưới để bắt đầu."
- Không lặp một thông tin ở hai chỗ trên cùng màn hình. Chừa chỗ cho chuỗi dài hơn khoảng 30%.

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
  | `new` | Sẻ: có tin mới | Mắt cười, có chấm | Nhảy hai nhịp, hai vạch hót hiện rồi tắt, chấm bật ra (1,7 s) | Vừa bật gói, liên kết thành công |
  | `unread` | Sẻ: còn chưa đọc | Mắt cười, có chấm | Chấm bật ra (450 ms) | Hàng chờ còn thẻ |
  | `quiet` | Sẻ: đang yên lặng | Hạ mình, mắt nhắm, có chữ z | Hạ xuống, chữ z trôi lên (1,2 s) | Đã tắt "Gửi thẻ" |
  | `offline` | Sẻ: mất kết nối | Mờ một nửa, mắt nhắm | Quay nhìn trái rồi quay lại, sau đó mờ đi (1,4 s) | Banner mất mạng |
  | `attention` | Sẻ: cần xử lý | Mắt tròn to, có dấu "!" | Lắc ±10° quanh chân, dấu "!" bật ra (700 ms) | Hết phiên, trạng thái rỗng cần làm gì đó, đăng nhập lỗi |

- **Năm bảng màu:** Sương sớm (`mist`), Trà xanh (`matcha`), Biển lặng (`ocean`), Hoàng hôn dịu (`dusty`),
  Oải hương (`lavender`). Mã màu lấy từ `Theme/Palette.swift` và đã có sẵn trong `tokens.css`.
- **Lịch bảng màu:** theo `Theme/PaletteSchedule.swift` của app Mac. Có năm khung giờ bắt đầu lúc 05, 09, 13,
  17 và 20 giờ. Mỗi ngày năm bảng màu được xáo theo hạt giống `năm*10000 + tháng*100 + ngày` (SplitMix64 và
  Fisher–Yates). Trước 05 giờ dùng bảng của khung tối hôm trước. Bản web là các hàm `paletteOrder` và
  `paletteAt` trong prototype. Khi sang khung giờ mới, màu chuyển trong 2,4 giây.
- **Nền Aurora:** ba đốm màu mờ (`.aurora i`) lấy từ `--a1`, `--a2`, `--a3` trên một lớp cố định phía sau
  trang.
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
- **Toast:** dùng cho việc vừa xong mà hoàn tác được, ví dụ "đã thuộc" hay bỏ đánh dấu.
  - Toast sống 4,2 giây và có thanh đếm ngược. Rê chuột hoặc focus vào thì dừng đếm.
  - Có nút "Hoàn tác", và Ctrl Z cũng hoàn tác.
  - Hiện tối đa ba toast cùng lúc.
- **Banner:** chỉ dùng cho lỗi chung, đặt ở đầu trang và có `role="alert"`.
  - Mất mạng: Sẻ `offline`, nút "Thử kết nối lại".
  - Hết phiên: Sẻ `attention`, nút "Đăng nhập lại", kèm câu báo cài đặt vẫn còn nguyên.
- **Xác nhận tại dòng:** "Huỷ liên kết" và "Phát hành" mở một hàng xác nhận ngay tại dòng, focus vào nút an
  toàn ("Giữ lại"), Escape để đóng. Không dùng `confirm()` của trình duyệt.
- **Đang tải:** dùng khung xương (`.sk`) đúng hình của nội dung. Nút đang chạy thì đổi chữ ("Đang thêm…") và
  bị khoá.
- **Thẻ xem trước:** đổi ngôn ngữ dịch thì thẻ lật; bật/tắt gói hoặc xem thẻ khác thì thẻ trượt; tắt
  "Gửi thẻ" thì thẻ chuyển xám và Sẻ chuyển `quiet`.

## 8. Chuyển động

Đặc tả đầy đủ gồm tác nhân, thời lượng, easing và bản Reduce Motion của từng chuyển động nằm ở mảng `MOTION`
và trang `#/spec` của prototype. Dưới đây là bốn nhóm cùng các thông số phải giữ.

**Phản hồi thao tác** (150 đến 420 ms):

- Thẻ xem trước lật: mặt cũ xoay 75° trong 170 ms, mặt mới xoay vào trong 300 ms. Thẻ trượt: ra 260 ms,
  vào 340 ms.
- Dòng bay từ "Gần đây" sang "Đã thuộc" trong `--dur-flight`.
- Số đổi bằng cách cuộn số (`rollText`, 340 ms) hoặc đếm dần (`countTo`, `--dur-count`).
- Nền chọn của nhóm nút (`.seg .ind`) trượt sang lựa chọn mới trong `--dur-m`.
- Gợn sóng khi bấm nút kéo dài 560 ms. Công tắc trượt núm trong `--dur-s`.
- Chuyển trang dùng View Transitions; trình duyệt không hỗ trợ thì dùng class `#app.enter`.

**Theo con trỏ** (chỉ với chuột, `pointer: fine`):

- Vòng con trỏ (nội suy 0,3 mỗi khung hình) và quầng sáng (0,08).
- Đèn rọi `.spot` trên thẻ và dòng.
- Thẻ xem trước nghiêng tối đa 7° theo trục X và 9° theo trục Y, kèm vệt sáng.
- Nút chính hút theo con trỏ (`data-magnetic`), lệch theo 18% khoảng cách ngang và 28% khoảng cách dọc.
- Mắt Sẻ nhìn theo con trỏ, lệch tối đa 0,7 đơn vị ngang và 0,5 đơn vị dọc trên lưới 24.

**Theo cuộn.** Các giá trị đi theo đúng vị trí cuộn, nên cuộn ngược lại thì hiệu ứng chạy ngược. Hàm
`scrubScroll` ghi hai biến CSS trong `requestAnimationFrame`:

- `--x` cho phần đầu trang: bắt đầu tăng khi phần đầu đã cuộn được 15% chiều cao của nó, và đạt 1 sau thêm
  60% nữa.
- `--p` cho từng khu vực và từng dòng: bằng 0 khi mép trên ở đáy màn hình. Khu vực đạt 1 khi mép trên lên tới
  60% màn hình tính từ dưới; dòng đạt 1 khi lên tới 22%.
- Gần cuối trang, nếu không cuộn tới được mốc đó, giá trị đạt 1 tại điểm cuộn xa nhất, nên không phần nào bị
  kẹt ở giữa chừng.

| Hiệu ứng | Thông số |
|---|---|
| Phần đầu lùi xa (chỉ khi rộng hơn 860 px) | Lời chào lên 140 px; thẻ xem trước ngả 22°, thu 16%, xuống 90 px, mờ hẳn ở 2/3 quãng; ba ô cài đặt dạt phải 40, 90 và 140 px |
| Tiêu đề khu vực | Trượt từ trái 90 px, giãn chữ 0,25em thu về 0, hiện dần; xong ở 55% quãng của khu vực |
| Thẻ gói xoè | Bay lên 160 px, xoay `(i − 1) × 7°`, thu 14%; thẻ sau trễ hơn thẻ trước 0,25 |
| Khung dựng lên | Ngả 26° rồi dựng thẳng, nhô lên 90 px, thu 10% |
| Dòng trượt vào | Dòng từ vào từ trái, dòng máy Mac vào từ phải, 56 px |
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
- Reduce Motion: CSS `html.rm` ép `--p: 1` và `--x: 0`, ẩn vòng con trỏ và quầng sáng, bỏ nghiêng, hút, gợn và
  bay. JavaScript kiểm `reduced()` trước khi chạy bất kỳ chuyển động nào.

## 9. Bố cục

- **Khung trang:** `.wrap` rộng tối đa 1180 px, lề ngang `max(16px, 4vw)`.
- **Thanh trên cùng:**
  - Gồm logo Sẻ kèm chữ "What's up", nhóm nút khu vực (chỉ có ở trang của tôi), liên kết "Quản trị" hoặc
    "Của tôi", và avatar.
  - Avatar mở menu chứa email và "Đăng xuất". Escape hoặc bấm ra ngoài thì đóng menu.
  - Ở chiều rộng 640 px trở xuống, nhóm nút khu vực xuống hàng thứ hai.
- **Trang của tôi** có bốn khu vực, mỗi khu vực một `section.scene`:
  1. **Thẻ:** Sẻ và lời chào; ba con số (thẻ mỗi ngày, số gói, hàng chờ); thẻ xem trước bên trái; ba ô
     cài đặt bên phải: Gửi thẻ, Nhịp gửi, Ngôn ngữ dịch.
  2. **Gói:** lưới thẻ gói, mỗi thẻ rộng tối thiểu 250 px.
  3. **Từ:** một khung có hai tab "Gần đây" và "Đã thuộc" kèm số đếm. Ô tìm chỉ hiện ở tab "Đã thuộc".
  4. **Máy Mac:** danh sách máy đã liên kết.

  Nhóm nút khu vực sáng theo khu vực đang xem: khu vực có mép trên đã qua 35% màn hình, hoặc khu vực cuối
  cùng khi đã cuộn tới đáy.
- **Liên kết:** bố cục giữa trang, ba bước, vòng đếm ngược 5 phút, nút "Liên kết" và "Huỷ".
- **Quản trị:** bảng có sắp xếp và tìm kiếm. Ở 720 px trở xuống, bảng chuyển thành thẻ và có thanh sắp xếp.
- **Điểm gãy:**
  - 860 px: phần đầu trang về một cột và tắt hiệu ứng lùi xa.
  - 640 px: thanh trên cùng xuống hai hàng.
  - 520 px: khung thu nhỏ lề trong.
  - 360 px: chiều rộng nhỏ nhất phải dùng được, không cuộn ngang.
- **Tooltip** chỉ tạo bong bóng khi đang hiện, và tự dịch vào trong nếu nằm sát mép màn hình
  (`placeTip`).

## 10. Mười tám component

Mỗi component có đủ trạng thái: mặc định, hover, focus, đang tải, rỗng, lỗi, tắt, sáng và tối. Trang
`#/kitchen` của prototype bày sẵn từng ô một.

| # | Component | Trong prototype | Điểm phải giữ |
|---|---|---|---|
| 1 | Màn đăng nhập | `renderLogin`, `clerkHTML` | Chỉ có Sẻ, lời chào hiện từng chữ, một dòng mô tả và khung Clerk. |
| 2 | Thanh trên cùng | `topbarHTML` | Menu avatar; "Quản trị" chỉ hiện với admin. |
| 3 | Lưu, toast, banner | `saveHTML`, `toast`, `showBanner` | Mục 7. |
| 4 | Thẻ xem trước | `renderPreview`, `previewInner` | Lật, trượt, nghiêng; dòng "Dịch bởi <provider>" khi có. |
| 5 | Gửi thẻ | `sendHTML` | Công tắc lớn kèm chữ trạng thái. |
| 6 | Nhịp gửi | `intervalBody` | Thanh trượt 5 đến 1440 phút, bong bóng giá trị, bốn mốc, câu "≈ N thẻ mỗi ngày". |
| 7 | Ngôn ngữ dịch | `langsHTML` | Nhóm nút có nền trượt; "Theo máy" giải thích trong tooltip. |
| 8 | Thẻ gói | `packCardHTML` | Công tắc, số từ, "Nguồn và giấy phép" mở rộng, chừa chỗ cho nhãn "đã mua". |
| 9 | Từ gần đây | `recentHTML`, `wordRowHTML` | Nút "Đã thuộc" dạng biểu tượng, dòng bay sang tab kia, có Hoàn tác. |
| 10 | Từ đã thuộc | `knownHTML` | Tìm kiếm, "Bỏ đánh dấu", rỗng có Sẻ. |
| 11 | Thiết bị | `devicesHTML`, `deviceRowHTML` | Chấm xanh khi vừa dùng, xác nhận tại dòng. |
| 12 | Luồng liên kết | `linkBodyHTML` | Ba bước, Sẻ nhảy lên hót và mảnh thẻ bay về Mac khi thành công, lỗi hết hạn có hướng dẫn mở lại. |
| 13 | Bảng người dùng | `usersTableHTML`, `forbiddenHTML` | Sắp xếp, tìm, "Không có quyền". |
| 14 | Bảng và trang gói | `packsTableHTML`, `packPageHTML`, `createFormHTML` | Nháp hoặc phát hành, có xác nhận. |
| 15 | Ô thêm từ | `addWordsHTML`, `tallyHTML` | Đếm hợp lệ, trùng và bị loại ngay khi dán; kéo thả file `.txt`. |
| 16 | Tiến độ pipeline | `stepsHTML`, `stepHTML` | Thanh cập nhật trực tiếp, "Chạy lô tiếp ngay", "Chờ hạn mức", bấm số lỗi để xem lý do. |
| 17 | Đồng hồ hạn mức | `meterHTML` | Ngưỡng 95%, đổi màu dần, không nhấp nháy. |
| 18 | Xuất CSV | `csvHTML` | Một nút cho mỗi ngôn ngữ, một dòng lệnh CLI để nhập lại, kèm nút chép. |

## 11. Kiểm tra trước khi xong một trang

- [ ] Không có mã màu, khoảng cách hay thời lượng viết thẳng ngoài token.
- [ ] Mọi thao tác ghi có đủ ba trạng thái lưu, và lỗi trả về giá trị cũ kèm "Thử lại".
- [ ] Dữ liệu từ server chỉ được đưa vào trang qua `textContent`.
- [ ] Đi được toàn trang bằng bàn phím: nhóm nút và tab dùng phím mũi tên, Escape đóng menu và hàng xác nhận,
      focus luôn nhìn thấy được.
- [ ] Bật Reduce Motion của hệ thống: không còn chuyển động trượt, nghiêng, bay hay theo cuộn.
- [ ] Ở chiều rộng 360 px không có cuộn ngang, và thanh trên cùng không chồng chữ.
- [ ] Kiểm sáng và tối, ít nhất với bảng màu sáng nhất và tối nhất.
- [ ] Console không có lỗi.

## 12. Việc chưa chốt

- Tên gói, nguồn và giấy phép trong prototype là dữ liệu tạm. Nội dung thật lấy từ dữ liệu gói khi plan
  pipeline chạy.
- Ticket gắn mỗi khung giờ với một tên bảng màu cố định. Bộ design này theo app Mac (xáo bảng màu mỗi ngày) để
  web và Mac luôn cùng màu. Nếu chủ dự án muốn gắn cố định thì phải đổi cả `PaletteSchedule.swift`.
