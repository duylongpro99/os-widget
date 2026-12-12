# Báo cáo: app hiển thị các loại mục từ vựng (phrase, idiom, collocation)

Nhánh `app-vocab-item-kinds` (từ main b0d1ee5). Thẻ idiom, phrase và collocation giờ hiển thị trong popup, widget từ vựng, hàng compact và cửa sổ chi tiết: không còn dòng IPA khi không có, nhãn loại thay cho POS, tiêu đề dài 200 ký tự không tràn.

## Thay đổi

- `Model/VocabContent.swift`: thêm `Kind` (`word`, `phrase`, `idiom`, `collocation`); `ipa` và `pos` thành `String?`. Body không có `kind` hoặc có kind lạ được coi là `word`; chỉ `word` mới bắt buộc `ipa`/`pos` không trống (giống `crates/envelope/src/vocab.rs`). `tag` = `pos` nếu có, không thì tên loại theo ngôn ngữ đang hiển thị. `pronunciationLine(withTag:)` cho widget.
- `Model/VocabLanguage.swift`: `VocabLabels` thêm `phrase`, `idiom`, `collocation` cho cả hai ngôn ngữ (vi: `cụm từ`, `thành ngữ`, `kết hợp từ`; en: `phrase`, `idiom`, `collocation`) và `name(of:)`.
- `Cards/VocabCardView.swift` (popup card), `Cards/Compact/CompactVocabView.swift`, `Cards/VocabPronunciation.swift` (mới, dùng cho thẻ mở rộng và cửa sổ chi tiết), `App/MenuBar/ExpandedItemCard.swift`, `App/Detail/DetailWindowView.swift`, `Widget/VocabWidgetView.swift`: ẩn hàng IPA khi `nil`, hiện `tag`.
- `Cards/ItemDetailContent.swift`: dòng `"(nhãn) gloss"`, tách thành `summary(of:language:)` để kiểm thử. Nhãn không phụ thuộc vào `summary` do server ghi.
- Giới hạn dòng cho tiêu đề dài: thẻ popup 2 dòng cắt cuối; thẻ mở rộng 3 dòng (thu nhỏ tới 0.6); cửa sổ chi tiết 4 dòng (thu nhỏ tới 0.5); widget 2 dòng (thu nhỏ tới 0.5); hàng compact 1 dòng như trước.

## Kiểm chứng

- `swift test` (qua heavy-run): 519 test, 46 suite, đều qua (trước đó 502/45). 17 test mới trong `VocabItemKindTests`: idiom không `ipa`/`pos` decode được; word thiếu `ipa` hoặc `pos` vẫn `nil`; kind lạ thành word; body không có `kind` là word; `null` và chuỗi trống coi như thiếu; nhãn theo ngôn ngữ; dòng chi tiết; render popup, từng cỡ hàng compact và nội dung chi tiết với tiêu đề 200 ký tự.
- Build Debug `xcodebuild ... build`: BUILD SUCCEEDED (app và widget). Không mở app nào; tiến trình `OSWidget` đang chạy là bản đã cài trong /Applications, không phải của phiên này.
- Ảnh render offscreen nằm trong `plans/reports/cook-app-vocab-item-kinds-renders/`:
  - popup: `popup-idiom.png`, `popup-long.png`
  - hàng compact: `compact-small-long.png`
  - chi tiết: `detail-content-long.png`
  - widget từ vựng: `widget-idiom-medium.png`, `widget-long-small.png`
  - Khi review, thư mục được rút gọn còn các ảnh trên (idiom và tiêu đề dài); `popup-idiom.png` và `popup-long.png` được render lại từ commit cuối, vì bản cũ là ảnh của một lần thử trước, cắt tiêu đề ở giữa. Các ảnh còn lại dựng lại được bằng `OSWIDGET_RENDER_DIR`, trừ ảnh widget.
- Ảnh test được ghi khi đặt `OSWIDGET_RENDER_DIR`. Ảnh widget do một package SwiftPM tạm ngoài repo (liên kết tới `Widget/*.swift`) dựng ra, vì view widget nằm trong target extension nên test của package không với tới; package đó không được commit.

## Giới hạn

- Ảnh chụp trên máy thật (cửa sổ chi tiết có band, popup đầy đủ) chuyển sang giai đoạn nghiệm thu, theo quyết định của giám sát. Cửa sổ chi tiết chỉ có ảnh nội dung (`ItemDetailContent`), không có ảnh band tiêu đề vì view đó nằm trong target app.
- Widget cỡ nhỏ: với tiêu đề 2 dòng, phần định nghĩa bị cắt còn 1–3 dòng tuỳ chỗ trống (không tràn).
