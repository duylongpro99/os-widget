# Thiết kế prototype component tương tác cho web app What's up

> **Trạng thái: đã xong (2026-12-07).** Chủ dự án duyệt prototype v2; kết quả là [bộ design web](../web-design-system.md).
> Cập nhật 2026-12-13 để khớp các quyết định sau đó:
> - Sẻ (chim sẻ tròn, đặc, có chi tiết khoét rỗng) thay Peek từ 2026-12-07, ở app Mac và trên web.
> - Pipeline làm giàu và dịch máy đã bỏ ngày 2026-12-12. Chủ dự án nhập file Excel hoặc JSON đã dịch sẵn bằng CLI
>   ([pack-import-format.md](../pack-import-format.md)); trang nhập gói trên web là việc tiếp theo của plan
>   multi-user-web-app ([followup-pack-import-web-page.md](../../plans/261202-1503-multi-user-web-app/followup-pack-import-web-page.md)).
>   Vì vậy component 16 đến 18 và phần "chạy làm giàu rồi dịch" của luồng (c) không còn dùng.
>
> **Marketplace revision 2026-12-13.** Web thành cửa hàng gói
> ([phase 1 của multi-user-web-app](../../plans/261202-1503-multi-user-web-app/phase-01-marketplace-design.md)):
> đăng nhập bằng email và mã 6 số từ app Mac, Cửa hàng, Trang gói, Thư viện và Quản trị (sửa mô tả và giá).
> Trang liên kết máy, danh sách thiết bị, ngôn ngữ dịch, đăng nhập Clerk và thẻ xem trước đã bỏ. Prototype và
> [bộ design web](../web-design-system.md) đã cập nhật theo; bản này chờ chủ dự án duyệt.

## Goal

What's up sắp có web app để người dùng quản lý thẻ từ vựng gửi tới máy Mac của họ, và để admin quản lý gói
ngôn ngữ. Cần một bộ component có prototype bấm được, chạy được, để đội dev dựng web app từ đó. Yêu cầu
quan trọng nhất: web app phải phản hồi người dùng ở mọi thao tác, có chuyển động và trạng thái sống động,
không phải một trang form tĩnh bấm "Lưu". Người dùng mở trang vài lần mỗi tuần; mỗi lần mở phải thấy dễ chịu
và có gì đó "đang sống", nhưng không ồn ào.

## Context

- **Sản phẩm.** What's up là app thanh menu macOS kèm widget desktop. Server gửi thẻ từ vựng theo chu kỳ (từ,
  phiên âm, từ loại, nghĩa, câu ví dụ, phát âm). Web app không hiển thị thông báo; nó là nơi cấu hình và quản
  lý. Thẻ vẫn hiện trên Mac.
- **Web app là phần mở rộng của What's up, không phải bản sao.** Không dựng lại trên web những gì app Mac và
  widget đã làm (hiển thị thẻ, lịch sử thông báo, chi tiết thẻ). Web chỉ làm những việc app Mac không làm:
  chọn gói ngôn ngữ và ngôn ngữ dịch, chỉnh nhịp gửi, quản lý từ đã thuộc, liên kết máy, và toàn bộ phần quản
  trị. Thẻ xem trước (component 4) chỉ để thấy hệ quả của một thay đổi cài đặt, không phải nơi học từ.
- **Người dùng.** Đăng nhập bằng Google (qua Clerk, chỉ Google). Một admin duy nhất là chủ dự án. Sau này gói
  ngôn ngữ sẽ được bán, nên trang gói phải trông như một sản phẩm đáng tiền.
- **Ngôn ngữ giao diện.** Tiếng Việt.
- **Bản sắc đã chốt cho app macOS, web phải nối tiếp:**
  - Tên hiển thị "What's up". Lời chào đổi ngẫu nhiên: "What's up!", "Yo!", "Ê!", "Hey!".
  - Nhân vật Sẻ: một chú chim sẻ tròn, đặc, có mắt và cánh khoét rỗng, có sáu trạng thái (idle, có tin mới,
    còn chưa đọc, yên lặng, mất kết nối, cần xử lý). Sẻ thay Peek ngày 2026-12-07. Mỗi lần đổi trạng thái chạy đúng một animation ngắn
    (tối đa 2 giây); idle thì chớp mắt mỗi 2 đến 3 phút.
  - Năm bảng màu gradient dịu theo khung giờ: Sương sớm (05–09), Trà xanh (09–13), Biển lặng (13–17), Hoàng
    hôn dịu (17–20), Oải hương (20–05). Mỗi bảng có bản sáng và tối. Nền widget kiểu "Aurora" (mesh gradient
    mềm).
  - Chủ dự án đã **từ chối** tông san hô/đào ("giống Claude Code") và gradient rực. Chỉ dùng gradient dịu, dễ
    nhìn.
  - Tham khảo trực quan: các demo HTML trong `plans/reports/design-261130-*.html`, bản mới nhất là
    `plans/reports/design-261130-1830-whats-up-aurora-detail-demo.html`.
- **Kỹ thuật web app (ràng buộc khi thiết kế).** Trang tĩnh do Cloudflare Worker phục vụ; HTML, CSS và
  JavaScript thuần, không framework, không bundler; font hệ thống; sáng/tối theo `prefers-color-scheme`. Mọi
  thao tác ghi ngay lên server (không có nút "Lưu" chung). Chi tiết trang và API:
  `plans/261202-1503-multi-user-web-app/phase-04-web-app.md` (trang người dùng, liên kết, quản trị) và
  `plans/261202-1503-multi-user-web-app/followup-pack-import-web-page.md` (trang nhập gói, thay trang quản trị
  pipeline cũ).

## Requirements

### 1. Nguyên tắc tương tác (áp dụng cho mọi component)

1. **Phản hồi tức thì.** Mọi thao tác đổi giao diện ngay (optimistic), rồi hiện trạng thái lưu: đang lưu, đã
   lưu (một dấu nhỏ tự mờ đi), lỗi (trả về giá trị cũ kèm lời giải thích và nút "Thử lại"). Không thao tác nào
   bắt người dùng chờ mà không thấy gì.
2. **Chuyển động có nghĩa.** Chuyển động dùng để nói chuyện gì vừa xảy ra: một thẻ bay vào danh sách "Đã
   thuộc", một số đếm tăng dần, một công tắc kéo theo cả thẻ gói sáng lên. Không có chuyển động trang trí lặp
   mãi.
3. **Xem trước trực tiếp.** Thay đổi nào ảnh hưởng tới thẻ trên Mac thì phải thấy ngay trên một bản xem trước
   thẻ ở web (đổi ngôn ngữ dịch, bật tắt gói, đổi chu kỳ).
4. **Sẻ là người dẫn đường.** Sẻ xuất hiện ở trạng thái rỗng, lúc tải, lúc lỗi, lúc liên kết máy thành
   công, với biểu cảm khớp sáu trạng thái đã có. Không biến Sẻ thành mascot nói nhiều.
5. **Nền sống theo giờ.** Nền trang dùng bảng màu của khung giờ hiện tại, cùng quy tắc với app Mac; đổi khung
   giờ thì chuyển màu chậm và mượt.
6. **Tôn trọng Reduce Motion.** Khi `prefers-reduced-motion` bật: không có chuyển động trượt, nảy hay lặp; chỉ
   giữ đổi màu và mờ dần ngắn. Mỗi animation trong prototype phải ghi rõ bản thay thế khi Reduce Motion bật.
7. **Bàn phím và trình đọc màn hình.** Mọi điều khiển dùng được bằng bàn phím, có focus nhìn thấy được,
   có nhãn cho trình đọc màn hình. Độ tương phản chữ đạt WCAG AA trên mọi bảng màu, cả sáng lẫn tối.
8. **Nhịp độ.** Phần lớn chuyển động trong khoảng 150–400 ms; chuyển trạng thái của Sẻ tối đa 2 giây. Ghi
   đường cong easing và thời lượng thành token dùng chung.

### 2. Component cần thiết kế

Mỗi component có đủ các trạng thái: mặc định, hover, focus, đang tải, rỗng, lỗi, tắt (disabled), sáng và tối.
Các gợi ý tương tác bên dưới là hướng đi; designer được đề xuất cách khác tốt hơn nếu giữ đúng nguyên tắc ở
mục 1.

**Khung và phiên đăng nhập**

1. **Màn hình đăng nhập.** Chỉ có component đăng nhập của Clerk (một nút Google). Thiết kế phần bao quanh:
   lời chào ngẫu nhiên, Sẻ, nền theo giờ. Không có form email/mật khẩu.
2. **Thanh trên cùng.** Avatar và email, nút đăng xuất, liên kết "Quản trị" (chỉ admin thấy).
3. **Thông báo lưu và lỗi chung.** Toast nhỏ cho "đã lưu", banner cho lỗi mạng hoặc hết phiên, có nút thử lại.

**Trang của tôi**

4. **Thẻ xem trước (component trung tâm).** Bản sao thẻ từ vựng như trên Mac: từ, phiên âm, từ loại, nghĩa
   ngắn, định nghĩa, ví dụ, nút phát âm, dòng "Dịch bởi Google" khi bản dịch đến từ Google. Khi người dùng đổi
   ngôn ngữ dịch, thẻ chuyển giữa bản gốc và bản dịch bằng một chuyển động lật hoặc mờ chéo. Có thể bấm để
   xem thẻ mẫu khác.
5. **Công tắc "Gửi thẻ từ".** Bật/tắt toàn bộ việc gửi. Tắt thì thẻ xem trước và Sẻ chuyển sang trạng thái
   yên lặng.
6. **Chọn chu kỳ (5–1440 phút).** Thanh trượt hoặc các mốc gợi ý (15 phút, 30 phút, 1 giờ, 2 giờ), kèm câu
   diễn giải sống, ví dụ chọn 1 giờ thì hiện "Khoảng 24 thẻ mỗi ngày". Số thay đổi theo tay kéo.
7. **Chọn ngôn ngữ dịch.** "Theo máy" và các ngôn ngữ mà gói có bản dịch. Kèm một dòng giải thích ngắn về
   "Theo máy" (dùng ngôn ngữ ưu tiên của macOS). Đổi lựa chọn thì thẻ xem trước đổi theo (component 4).
8. **Thẻ gói ngôn ngữ.** Tên gói, ngôn ngữ gốc, các ngôn ngữ dịch có sẵn, số từ, công tắc bật/tắt, nguồn dữ
   liệu và giấy phép (mở rộng khi bấm). Bật gói thì thẻ sáng lên và số từ trong hàng chờ cập nhật. Thiết kế để
   sau này thêm trạng thái "đã mua" và "chưa mua" mà không phải vẽ lại (chỉ cần chừa chỗ, không vẽ luồng mua).
9. **Danh sách "Từ gần đây".** Các thẻ đã nhận gần đây, mỗi dòng có nút "Đã thuộc". Bấm thì dòng đó bay sang
   danh sách "Từ đã thuộc" và có "Hoàn tác" trong vài giây.
10. **Danh sách "Từ đã thuộc".** Tìm kiếm, nút "Bỏ đánh dấu" từng từ (từ quay lại hàng chờ, có chuyển động
    ngược lại). Trạng thái rỗng có Sẻ.
11. **Danh sách thiết bị.** Tên máy, ngày liên kết, lần dùng cuối (dạng "5 phút trước"), nút "Huỷ liên kết"
    có bước xác nhận ngay tại dòng (không dùng hộp thoại của trình duyệt).

**Trang liên kết máy Mac**

12. **Luồng liên kết.** Ba bước: đăng nhập, xác nhận "Liên kết máy Mac này với tài khoản <email>?" (Liên kết /
    Huỷ), thành công ("Đã gửi về app, có thể đóng trang này"). Bước thành công là khoảnh khắc vui nhất của sản
    phẩm: Sẻ nhảy lên, một chuyển động ngắn từ trang web "bay" về phía máy Mac. Trạng thái lỗi khi đường dẫn
    sai hoặc hết hạn (5 phút): giải thích và hướng dẫn mở lại từ app.

**Trang quản trị (chỉ admin)**

13. **Bảng người dùng.** Email, ngày tạo, số thiết bị, gói đang bật, thẻ gần nhất. Sắp xếp, tìm kiếm. Trạng
    thái "Không có quyền" cho người không phải admin.
14. **Bảng và trang chi tiết gói.** Tạo gói, trạng thái nháp/phát hành (chuyển trạng thái có xác nhận), ngôn
    ngữ gốc, ngôn ngữ đích, nguồn và giấy phép.
15. **Ô thêm từ.** Dán danh sách từ hoặc kéo thả file. Khi dán, hiện ngay số từ hợp lệ, từ trùng, từ bị loại,
    trước khi gửi.
16. *(Không còn dùng từ 2026-12-12: pipeline đã bỏ.)* **Tiến độ pipeline.** Hai bước "Làm giàu" và "Dịch sang <ngôn ngữ>": nút chạy, nút "Chạy lô tiếp ngay", số
    từ theo trạng thái (chờ, xong, lỗi kèm lý do), thanh tiến độ cập nhật trực tiếp trong lúc chạy, trạng thái
    "Chờ hạn mức" khi các dịch vụ dịch hết hạn mức tháng. Bấm vào số lỗi thì mở danh sách từ lỗi và lý do.
17. *(Không còn dùng từ 2026-12-12.)* **Đồng hồ hạn mức dịch vụ dịch.** Mỗi dịch vụ (Azure, Google, DeepL): số ký tự đã dùng trên hạn mức tháng,
    ngưỡng dừng 95%, trạng thái hết hạn mức tới ngày nào, công tắc bật/tắt dịch vụ. Gần ngưỡng thì đổi màu dần,
    không nhấp nháy.
18. *(Không còn dùng từ 2026-12-12.)* **Xuất CSV để duyệt bản dịch.** Nút tải file CSV của một ngôn ngữ, kèm một dòng hướng dẫn rằng file đã sửa
    được nhập lại bằng CLI (web không có chức năng nhập).

### 3. Sản phẩm bàn giao

1. Một prototype HTML/CSS/JavaScript thuần chạy được bằng cách mở file trong trình duyệt, đúng ràng buộc kỹ
   thuật ở phần Context, để dev lấy lại phần lớn mã. Dữ liệu giả nằm trong một file riêng, dễ thay bằng API
   thật. Nếu designer làm trên Figma trước, vẫn cần bản HTML này ở cuối.
2. Một trang "kitchen sink" liệt kê mọi component với mọi trạng thái ở mục 2, có công tắc đổi sáng/tối,
   đổi khung giờ (để xem năm bảng màu) và bật Reduce Motion giả lập.
3. Token thiết kế dạng CSS custom properties: màu của năm bảng màu (sáng và tối), khoảng cách, bo góc, đổ bóng,
   cỡ chữ, thời lượng và easing của chuyển động.
4. Bản đặc tả chuyển động: mỗi animation có tác nhân kích hoạt, thời lượng, easing và bản thay thế khi Reduce
   Motion bật.
5. Ba luồng bấm được từ đầu đến cuối: (a) người dùng mới đăng nhập, bật một gói, đổi ngôn ngữ dịch sang Tiếng
   Việt và thấy thẻ xem trước đổi; (b) liên kết một máy Mac; (c) admin tạo gói, thêm từ, chạy làm giàu rồi dịch
   và theo dõi tiến độ.

## Out of Scope (DO NOT)

- Không thiết kế luồng mua gói, thanh toán, giá.
- Không thiết kế thống kê học tập, chuỗi ngày học, bảng xếp hạng hay huy hiệu. Đây là quyết định phạm vi hiện
  tại.
- Không thiết kế trang xem hay nhận thông báo trên web, và không thiết kế Web Push. Thẻ chỉ hiện trên Mac.
- Không thiết kế lại app macOS hay widget. Chỉ dùng lại bản sắc đã chốt.
- Không dùng tông san hô/đào và gradient rực.
- Không dùng framework hoặc thư viện animation nặng. Nếu cần một thư viện nhỏ, ghi rõ lý do và kích thước để
  chủ dự án quyết định.
- Không thiết kế form đăng nhập bằng email/mật khẩu hay nhà cung cấp khác ngoài Google.

## Acceptance Criteria

- [ ] Đủ 18 component ở mục 2, mỗi component đủ các trạng thái (mặc định, hover, focus, đang tải, rỗng, lỗi,
      tắt, sáng, tối).
- [ ] Mọi thao tác ghi trong prototype có phản hồi tức thì và đủ ba trạng thái đang lưu, đã lưu, lỗi kèm hoàn
      tác hoặc thử lại.
- [ ] Đổi ngôn ngữ dịch, bật tắt gói và đổi chu kỳ đều làm thẻ xem trước hoặc câu diễn giải thay đổi ngay.
- [ ] Năm bảng màu theo khung giờ hiển thị đúng ở cả sáng lẫn tối; chữ đạt tương phản WCAG AA trên mọi bảng.
- [ ] Bật Reduce Motion thì không còn chuyển động trượt, nảy hay lặp, và giao diện vẫn dùng được đầy đủ.
- [ ] Dùng được toàn bộ bằng bàn phím; focus luôn nhìn thấy được.
- [ ] Ba luồng ở mục 3.5 bấm được từ đầu tới cuối.
- [ ] Prototype không dùng framework, chạy bằng cách mở file, không lỗi trong console.
- [ ] Bố cục dùng được ở chiều rộng 360 px (điện thoại) tới màn hình desktop lớn, không cuộn ngang.

## How to Verify

- Mở trang kitchen sink, đổi lần lượt sáng/tối, năm khung giờ và Reduce Motion; xem từng component.
- Bấm qua ba luồng ở mục 3.5, bằng chuột rồi bằng bàn phím.
- Bật VoiceOver trên macOS (Cmd+F5) và đi qua trang "Trang của tôi".
- Kiểm tương phản bằng công cụ của trình duyệt (DevTools, mục Accessibility) trên ít nhất bảng màu sáng nhất
  và tối nhất.
- Thu hẹp cửa sổ xuống 360 px và kiểm không có cuộn ngang.

## Constraints / Notes

- Chữ giao diện bằng tiếng Việt; chừa chỗ cho chuỗi dài hơn tiếng Anh khoảng 30%.
- Dữ liệu mẫu: dùng từ tiếng Anh thật kèm bản dịch tiếng Việt, ví dụ "serendipity", "meticulous",
  "garrulous". Không dùng chữ lorem ipsum.
- Server trả lỗi dạng `{"error": "<mã>"}`; prototype chỉ cần mô phỏng ba loại lỗi: mất mạng, hết phiên đăng
  nhập, và lỗi từ server.
- Nếu có điểm nào chưa rõ, hỏi chủ dự án trước khi tự giả định.
