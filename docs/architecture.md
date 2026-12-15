# Kiến trúc: os-widget

Cập nhật: 2026-11-30. Trạng thái: server (mục 3, 4.1 đến 4.3, 5 phía server) đã chạy trên bản deploy và qua nghiệm thu Giai đoạn 1, xem [roadmap.md](roadmap.md#giai-đoạn-1-server); app thanh menu và widget (mục 6) đã cài và qua nghiệm thu Giai đoạn 2 và 3; bộ từ vựng (mục 4.4, thẻ `vocab` và phát âm ở mục 6) đã chạy trên bản deploy và qua nghiệm thu Giai đoạn 4, xem [roadmap.md](roadmap.md#giai-đoạn-4-từ-vựng). Giai đoạn 0 có kết quả đo ở [roadmap.md](roadmap.md#giai-đoạn-0-kiểm-chứng). Các điểm còn ghi "chưa kiểm chứng" vẫn chờ giai đoạn 0 hoặc giai đoạn dùng tới chúng. Giao diện đã làm lại và đổi tên hiển thị thành "What's up" (mục 6, "Giao diện What's up"). Tài khoản, cửa hàng gói trên web và gửi theo từng người (mục 4.1, 4.5, 6 "Tài khoản, bản dịch và Đã thuộc", 7) đã triển khai ngày 2026-12-14 và chờ chủ dự án nghiệm thu, xem [roadmap.md](roadmap.md#giai-đoạn-7-cửa-hàng-gói-ngôn-ngữ). Yêu cầu nằm ở [prd.md](prd.md).

## 1. Tổng quan

Hệ thống có ba phần: bên gửi, server và client. Server là nơi duy nhất giữ dữ liệu và trạng thái; client chỉ giữ bản sao cục bộ.

```mermaid
flowchart LR
  subgraph Producers[Bên gửi]
    A1[Nhóm agent blog]
    A2[Cron từ vựng]
    A3[Hermes]
  end
  subgraph Cloud[Server]
    W[Cloudflare Worker<br/>Rust]
    DB[(Supabase Postgres<br/>items, events, users)]
    RT[Supabase Realtime]
  end
  subgraph Browser[Trình duyệt]
    WEB[Cửa hàng gói<br/>trang tĩnh cùng origin]
  end
  subgraph Mac[Mỗi máy Mac]
    APP[App thanh menu<br/>đồng bộ + lưu cục bộ]
    POP[Popup]
    WID[Widget extension]
    SH[(Kho dùng chung<br/>app và widget)]
  end
  A1 & A2 & A3 -->|POST /items| W
  W <-->|REST| DB
  DB --> RT
  RT -.->|tín hiệu: có sự kiện mới| APP
  APP <-->|GET /events, PATCH, DELETE| W
  WEB <-->|/api/*, cookie phiên| W
  APP --> POP
  APP --> SH --> WID
```

Ngoại lệ với việc server là nơi duy nhất giữ dữ liệu là nhắc nhở cục bộ: người dùng tạo chúng trên một Mac, chúng chỉ bắn và chỉ có dòng trên máy đó, không bao giờ lên server (mục 6, "Nhắc nhở cục bộ").

Hai nguyên tắc xuyên suốt:

- **Nội dung chỉ đi qua Worker.** Supabase Realtime chỉ báo "có gì mới", không mang nội dung. Mỗi người dùng có topic tín hiệu riêng và chỉ đọc được mục của chính mình (mục 4.5).
- **Định dạng không phụ thuộc client.** Envelope mô tả ngữ nghĩa, không mô tả giao diện SwiftUI.

## 2. Quyết định chính

| Quyết định | Lựa chọn | Lý do |
|---|---|---|
| Client Apple | Swift, SwiftUI, AppKit cho thanh menu | Widget bắt buộc extension native; dùng lại được cho iPhone. |
| Popup | `NSStatusItem` + panel không kích hoạt | `MenuBarExtra` không có API chính thức để mở bằng code; popup không được cướp focus. |
| Widget | WidgetKit | Đúng bề mặt desktop của hệ thống; chấp nhận cập nhật có độ trễ. |
| Server | Cloudflare Worker viết bằng Rust | Lựa chọn của chủ dự án; kiểu Rust dùng làm lớp validate. |
| Kho dữ liệu | Supabase Postgres | Lựa chọn của chủ dự án; có sẵn Realtime. |
| Đẩy tức thì | Supabase Realtime làm tín hiệu | Worker không tự fan-out được giữa các request; tránh phải thêm Durable Object. |
| Đồng bộ | Nhật ký sự kiện có số thứ tự | Một cơ chế cho cả mục mới lẫn đã đọc và xoá; máy nào cũng bắt kịp được. |
| Định dạng | Envelope JSON riêng, `kind` định kiểu | Renderer Swift của Adaptive Cards yếu, A2UI còn Alpha và quá nặng; cả hai khó chạy trong widget. |

ntfy đã được cân nhắc làm server và bị loại vì không lưu được trạng thái đã đọc và xoá theo từng mục.

## 3. Envelope

### 3.1 Request publish

```json
{
  "v": 1,
  "kind": "vocab",
  "source": "vocab-cron",
  "priority": "normal",
  "title": "serendipity",
  "summary": "(n.) sự tình cờ may mắn",
  "url": null,
  "ttl": 86400,
  "dedupe_key": "vocab-2026-11-22T10",
  "body": { }
}
```

| Trường | Bắt buộc | Ý nghĩa |
|---|---|---|
| `v` | có | Phiên bản envelope. Hiện là 1. |
| `kind` | có | Loại nội dung, quyết định schema của `body` và view hiển thị. |
| `source` | có | Tên bên gửi, hiện trên thẻ. |
| `priority` | không | `low`, `normal` (mặc định) hoặc `high`. `low` không tự mở popup. |
| `title` | có | Text thuần, một dòng. |
| `summary` | có | Text thuần, ngắn. Cùng `title` là hiển thị dự phòng ở mọi nơi. |
| `url` | không | Liên kết mở khi bấm vào thẻ. Phải bắt đầu bằng `http://` hoặc `https://`. |
| `ttl` | không | Số giây tồn tại, ít nhất 1. Server đổi thành `expires_at`. Mặc định 7 ngày (604800 giây). |
| `dedupe_key` | không | Gửi lại cùng khoá không tạo mục mới. Không được rỗng. |
| `body` | tuỳ `kind` | Dữ liệu riêng của loại nội dung. |

Server sinh `id` (UUID) và `created_at`. Bên gửi không đặt hai trường này. `source`, `title`, `summary` không được rỗng hoặc chỉ có khoảng trắng, và `title` không được chứa xuống dòng. Mọi quy tắc nằm trong hàm `envelope::parse` (mục 4.2), dùng chung cho Worker và CLI.

### 3.2 Các loại `body`

**`notification`**: `{ "text": "markdown ngắn" }`. `body` có thể bỏ trống; khi đó thẻ chỉ gồm `title` và `summary`.

**`vocab`**:

```json
{
  "word": "serendipity",
  "ipa": "/ˌser.ənˈdɪp.ə.ti/",
  "pos": "noun",
  "audio_url": null,
  "meanings": [
    { "definition": "…", "examples": ["…"] }
  ],
  "context": "…",
  "synonyms": ["chance", "fluke"],
  "antonyms": ["misfortune"],
  "translations": {
    "vi": {
      "gloss": "sự tình cờ may mắn",
      "meanings": [
        { "definition": "…", "examples": ["…"] }
      ],
      "provider": "azure"
    }
  }
}
```

Bắt buộc: `word` (không rỗng, một dòng vì nó thành `title` của thẻ), `meanings` (ít nhất một nghĩa, mỗi nghĩa có `definition` không rỗng). `kind` cho biết mục là gì: `word`, `phrase`, `idiom` hoặc `collocation`; thiếu `kind` nghĩa là `word`, và một `word` được ghi ra không có khoá `kind`, nên body lưu từ trước khi có trường này giữ nguyên từng byte. `ipa` và `pos` bắt buộc khi `kind` là `word`; với loại khác thì tuỳ chọn (cụm động từ có thể ghi `pos`), có thể bỏ hoặc ghi `null`, và không được ghi ra khi trống. Khi có, `ipa` và `pos` không rỗng, không chỉ có khoảng trắng. Thiếu `ipa` hoặc `pos` ở một `word` báo lỗi đúng trường, ví dụ `body.pos`. `kind` lạ bị từ chối. Tuỳ chọn: `audio_url` (HTTPS), `context`, `examples` trong mỗi nghĩa, `synonyms`, `antonyms`, `translations`. Các quy tắc này nằm trong `envelope::check_vocab`, mà `POST /items` dùng. Hàm SQL `pack_import` (mục 4.4) kiểm file nhập bộ từ theo cùng các quy tắc, kể cả quy tắc `kind`; một bộ fixture dùng chung (`crates/envelope/tests/fixtures/pack-import/`) chạy qua cả hai bên để chúng không lệch nhau ([định dạng file nhập](pack-import-format.md)).

`translations` là bản dịch theo mã ngôn ngữ, khoá khớp `^[a-z]{2,3}$`. Mỗi bản dịch có `gloss` (không rỗng, một dòng), `meanings` có đúng bằng số nghĩa của bản gốc, mỗi nghĩa dịch có `definition` không rỗng và đúng bằng số `examples` của nghĩa gốc cùng vị trí; `provider` (ví dụ `azure`, `google`, `deepl`) là tuỳ chọn, và app cần nó vì điều khoản của Google buộc ghi "Translated by Google" ở chỗ hiện bản dịch của Google. Lỗi nêu đúng trường, ví dụ `body.translations.vi.meanings[1].examples`. Body không có bản dịch thì không có khoá `translations`, nên giống hệt body trước khi có trường này. Bản dịch trong thẻ của bộ từ chỉ đến từ bảng `pack_word_translations` (mục 4.4), do `pack_import` ghi từ phần `translation` của file nhập, với `provider` để trống. Một bên gửi tự `POST /items` một body `vocab` có `translations` hợp lệ thì body đó tới client nguyên vẹn.

**`generic`**: `{ "blocks": [ … ] }`, mỗi block có trường `type`.

| Block | Trường | Tương ứng Adaptive Cards |
|---|---|---|
| `heading` | `text` | TextBlock cỡ lớn |
| `text` | `markdown` | TextBlock |
| `fields` | `items: [{label, value}]` | FactSet |
| `list` | `items: [string]`, `ordered` | TextBlock dạng danh sách |
| `image` | `url`, `alt` | Image |
| `code` | `text`, `language` | TextBlock đơn cách |
| `link` | `label`, `url` | Action.OpenUrl |

Tập block được giữ nhỏ có chủ ý để client Windows sau này ánh xạ được sang Adaptive Cards.

Quy tắc URL: `url` của envelope và `url` của block `link` phải bắt đầu bằng `http://` hoặc `https://`; `url` của block `image` và `audio_url` của `vocab` phải bắt đầu bằng `https://`, vì ảnh và âm thanh được tải tự động.

### 3.3 Quy tắc tiến hoá

- Client gặp `kind` lạ thì hiển thị `title` và `summary`. Client gặp block lạ thì bỏ qua block đó.
- Thêm trường tuỳ chọn không đổi `v`. Đổi nghĩa hoặc bỏ trường thì tăng `v`.
- Thêm một `kind` gồm ba việc: thêm biến thể vào kiểu Rust dùng chung, thêm kiểu `Codable` và view ở client, thêm bố cục rút gọn cho widget nếu cần.
Tên file và test cần thêm nằm ở [hướng dẫn](setup-guide.md#5-thêm-một-loại-nội-dung-mới).

## 4. Server

### 4.1 API của Worker

| Endpoint | Xác thực | Vai trò |
|---|---|---|
| `POST /items` | publish | Validate envelope, lưu mục cho chủ dự án (dòng `is_owner`). Trả về `{"id": "..."}`: 201 khi tạo mục mới; 200 với `id` của mục đã có khi cùng `dedupe_key` đã được lưu (kể cả khi mục đó đã bị xoá, hoặc đã hết hạn nhưng chưa bị job dọn dẹp hằng ngày lúc 03:17 UTC xoá hẳn), và không sinh sự kiện mới. Vì vậy một khoá cố định đi với `ttl` ngắn có thể nhận 200 mà không có mục nào hiện ra cho tới lần dọn tiếp theo. |
| `GET /items` | máy | `{"seq": <n>, "items": [...]}`: các mục của người dùng đó chưa xoá và chưa hết hạn, mới nhất trước, cùng `seq` mới nhất đọc trước danh sách. Dùng cho lần đồng bộ đầu và để đối chiếu định kỳ. |
| `GET /events?since=<seq>&limit=<n>` | máy | Các sự kiện có `seq` lớn hơn `since`, theo thứ tự tăng dần. `since` bắt buộc, số nguyên ≥ 0. `limit` mặc định 100, giá trị lớn hơn bị hạ về 100, giá trị nhỏ hơn 1 hoặc không phải số nguyên trả 400. Client gọi tiếp với `seq` cuối cùng khi nhận đủ một trang. Sự kiện `item.created` kèm toàn bộ mục trong trường `item`. |
| `PATCH /items/{id}` | máy | Body `{"read": true}` hoặc `{"read": false}`; body khác trả 400. 204 khi mục ở đúng trạng thái yêu cầu (gửi lại không sinh sự kiện mới); 404 khi mục không tồn tại hoặc đã bị xoá. |
| `DELETE /items/{id}` | máy | Xoá mềm. 204 khi mục tồn tại, dù vừa xoá hay đã xoá trước đó (xoá lại không sinh sự kiện); 404 khi không có mục đó. |
| `GET /packs` | publish | Mọi gói kèm chiều dịch, trạng thái và số mục (hàm SQL `pack_list`). |
| `POST /packs` | publish | Tạo một gói nháp. Body `{"slug", "name", "source_lang", "target_langs", "sources"}` (`target_langs` và `sources` tuỳ chọn, khoá lạ bị từ chối). 201 với gói; 409 khi slug đã có; 400 `{"error": "invalid pack", "message": …}` khi giá trị sai. |
| `GET /packs/{slug}` | publish | Gói kèm số mục và số bản dịch theo ngôn ngữ (`pack_counts`) và nguồn dữ liệu; 404 khi không có gói đó. |
| `PATCH /packs/{slug}` | publish | Đổi `name`, `target_langs`, `status` (`draft` hoặc `published`) hoặc `sources`. 200 với gói; 404 khi không có gói; 400 khi khoá hoặc giá trị sai. |
| `POST /packs/{slug}/import?dry_run=true\|false` | publish | Chuyển nguyên file nhập ([định dạng](pack-import-format.md)) sang hàm SQL `pack_import`, không parse trong Worker. `dry_run` bắt buộc, để một lệnh gõ thiếu không ghi thật. 200 `{"added", "updated", "unchanged", "other_langs_reset", "dry_run"}`; 422 `{"errors": [{"path", "message"}, …]}` với mọi lỗi của file (tối đa 200, phần còn lại đếm ở `more`) và không ghi gì; 404 `{"error": "pack not found"}` khi slug lạ; 413 khi body quá 5 MB; 400 khi body không phải JSON hoặc thiếu `dry_run`. |
| `POST /items/{id}/known` | máy | Đánh dấu từ của thẻ `vocab` đó là đã thuộc (`item_mark_known`). 204; 404 khi mục không phải của người đó, không phải thẻ từ gói, hoặc từ không còn trong gói. |
| `POST /account/register` | không | Body `{"email", "device_name", "code"?}`. Tạo tài khoản (hoặc, khi có `code` hợp lệ, thêm máy vào tài khoản đã có; tài khoản không còn máy nào thì thêm máy không cần mã) và một token máy. 201 `{"device_token", "email", "signal_topic", "supabase_url", "supabase_publishable_key"}`; 409 `email_taken` khi gmail đã có tài khoản còn máy mà không gửi mã; 400 `invalid_email`, `invalid_code`, `invalid_device_name`, `invalid_body`. |
| `GET /me` | máy | `{"email", "signal_topic", "supabase_url", "supabase_publishable_key", "timezone"}`. App lấy URL và khoá Supabase cho Realtime từ đây, nên Cài đặt chỉ hỏi URL Worker. |
| `PATCH /me` | máy | Body `{"timezone"}` (tên IANA). App gửi khi múi giờ của máy khác múi giờ của tài khoản. Trả như `GET /me`; 400 `invalid_settings` khi múi giờ lạ. |
| `POST /me/login-code` | máy | `{"code", "expires_at"}`: mã 6 số mới, sống 5 phút, thay mã cũ của tài khoản. |
| `DELETE /me/device` | máy | Gỡ máy đang gọi và xoá mọi phiên web của tài khoản (`device_delete`). 204. |
| `POST /api/login` | không, cần `Origin` | Body `{"email", "code"}`. 204 kèm `Set-Cookie` phiên web; 400 `invalid_code` cho mọi lỗi (gmail lạ, mã sai, hết hạn, hết lượt). |
| `POST /api/logout` | phiên, cần `Origin` | 204, xoá phiên và cookie. |
| `GET /api/me`, `PATCH /api/me` | phiên (`PATCH` cần `Origin`) | `{"email", "is_admin", "vocab_enabled", "interval_minutes", "timezone"}`; `PATCH` đổi một trong ba khoá sau (`user_update_settings`) và trả trạng thái mới, 400 `invalid_settings` khi giá trị sai. |
| `GET /api/store`, `GET /api/store/{slug}` | phiên | Gói đã xuất bản kèm `owned`, `enabled`, giá, mô tả và số mục theo loại (`store_list`); trang gói thêm nguồn và tối đa 6 mục mẫu (`store_pack`), 404 khi không có. |
| `POST /api/library/{pack_id}` | phiên, cần `Origin` | "Lấy gói" (`user_acquire_pack`): 204; 402 `not_for_sale` khi gói có giá; 404 khi không có gói. |
| `PUT /api/library/{pack_id}` | phiên, cần `Origin` | Body `{"enabled"}`, bật hoặc tắt gói đã có (`user_set_pack`). 204; 404 khi người đó không có gói. |
| `GET /api/words?filter=recent\|known` | phiên | Từ gửi gần đây hoặc từ đã thuộc (`user_words`); 400 `invalid_filter`. |
| `POST /api/known`, `DELETE /api/known/{pack_id}/{word}` | phiên, cần `Origin` | Đánh dấu (body `{"pack_id", "word"}`, chỉ với gói người đó sở hữu) hoặc bỏ đánh dấu đã thuộc (`user_mark_known`). 204; 404 khi không có từ đó. |
| `GET /api/admin/users`, `GET /api/admin/packs` | phiên của chủ dự án | Người dùng (`admin_users`) và gói kèm số mục, mô tả, giá. Người khác nhận 403. |
| `PATCH /api/admin/packs/{slug}` | phiên của chủ dự án, cần `Origin` | Chỉ đổi `description` và `price_vnd` (`pack_update`). 200; 400 `invalid_patch`; 404. |

Có ba loại thông tin xác thực, mỗi route nhận đúng một loại:

- **Token publish** (`Authorization: Bearer`, secret `PUBLISH_TOKEN` của Worker, so sánh thời gian hằng): chỉ gọi được `POST /items` và các route `/packs`. Lộ token này không cho đọc nội dung.
- **Token máy** (`Authorization: Bearer`): mỗi máy Mac một token, cấp khi liên kết (`POST /account/register`) hoặc bằng `scripts/new-device-token.sh` cho script. Worker băm SHA-256 rồi tìm trong `devices` (`device_user`); mọi route của máy chỉ đọc và ghi dữ liệu của người dùng sở hữu máy đó. Secret `CLIENT_TOKEN` cũ đã bỏ; token client cũ của Mac chủ dự án được giữ làm một máy của tài khoản chủ dự án.
- **Phiên web** (cookie `wu_session`, không có header `Authorization`): cấp bởi `POST /api/login`, Worker băm rồi tìm trong `web_sessions` (`web_session_user`). Mọi route `/api/` ghi (không phải `GET`) còn cần header `Origin` đúng bằng biến `WEB_ORIGIN`; `WEB_ORIGIN` rỗng thì không ghi được gì.

`/account/register` và `/api/login` không cần thông tin xác thực. Mọi route khác, kể cả đường dẫn không tồn tại, trả 401 khi không có thông tin xác thực hợp lệ, nên người lạ không dò được đường dẫn nào tồn tại; sau đó là 404 hoặc 405, rồi 403 khi đúng thông tin nhưng sai loại cho route, hoặc thiếu `Origin`. Trang web là file tĩnh trong `web/`, Worker phục vụ cùng origin qua khối `[assets]` của `crates/worker/wrangler.toml`; `run_worker_first` liệt kê mọi đường dẫn của Worker để file tĩnh không bao giờ che một route API.

Lỗi trả JSON `{"error": "<mã>"}`. Envelope sai trả 400 với `{"error": "invalid envelope", "field": "<đường dẫn>", "message": "<lý do>"}`, ví dụ `field` là `body.meanings[0]` khi nghĩa đầu tiên thiếu `definition`; `field` rỗng khi lỗi nằm ở gốc envelope, chẳng hạn thiếu `title`, và khi đó `message` nêu tên trường. `id` không phải UUID trả 404 mà không chạm tới Supabase. Supabase lỗi trả 502.

Client coi 404 của `PATCH` và `DELETE` là thao tác đã xong: mục đã bị xoá ở nơi khác hoặc đã bị dọn hẳn, nên hàng đợi gửi đi bỏ thao tác đó.

### 4.2 Bố cục mã Rust

Một Cargo workspace gồm ba crate:

- `envelope`: các kiểu dữ liệu của envelope, trong đó `body` là enum gắn thẻ theo `kind`. Đây là nguồn chân lý duy nhất của định dạng; một envelope hợp lệ khi `envelope::parse` chấp nhận nó (xem bên dưới).
- `worker`: các handler HTTP, dùng `workers-rs`, gọi Supabase qua REST.
- `cli`: binary `os-widget` cho agent và cron. Lệnh `os-widget publish` dựng envelope `notification` từ cờ (`--source`, `--title`, `--summary`, `--text`, `--link`, `--priority`, `--ttl`, `--dedupe-key`) hoặc đọc envelope đầy đủ từ `--file` (hoặc stdin với `-`), validate bằng `envelope::parse` trước khi gửi, rồi in `id`. URL server lấy từ `OS_WIDGET_SERVER` hoặc `--server`; token chỉ lấy từ `OS_WIDGET_PUBLISH_TOKEN`, không nhận qua cờ. Mã thoát 2 khi envelope sai, 1 với mọi lỗi khác.

Crate `envelope` có hàm `envelope::parse`, nhận byte JSON và trả envelope hoặc lỗi kèm `field` và `message`. Worker và CLI cùng gọi hàm này, nên hai bên áp đúng một bộ quy tắc.

Worker gọi Supabase bằng REST (PostgREST) với khoá service role lưu dưới dạng secret. Đây là đường ít rủi ro nhất từ Wasm; giai đoạn 0 đã chạy được đường này bằng `worker::Fetch`. Kết nối Postgres trực tiếp qua Hyperdrive là phương án thay thế nếu REST không đáp ứng; chưa kiểm chứng với `workers-rs`.

### 4.3 Cơ sở dữ liệu

```sql
create table items (
  id          text primary key,
  kind        text not null,
  source      text not null,
  priority    text not null default 'normal',
  title       text not null,
  summary     text not null,
  url         text,
  body        jsonb,
  user_id     uuid not null references users on delete cascade,
  dedupe_key  text,                -- unique (user_id, dedupe_key)
  vocab_pack_id uuid,              -- thẻ vocab: gói và từ, để "Đã thuộc" biết từ nào
  vocab_word  text,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz,
  read_at     timestamptz,
  deleted_at  timestamptz
);

create table events (
  seq        bigint generated always as identity primary key,
  type       text not null,        -- item.created | item.read | item.unread | item.deleted
  item_id    text not null,
  user_id    uuid not null,        -- chép từ mục, cho GET /events theo từng người
  created_at timestamptz not null default now()
);
```

- Một trigger trên `items` ghi một dòng vào `events` cho mỗi lần thêm, đổi `read_at` hoặc đặt `deleted_at`. Sự kiện và dữ liệu nằm trong cùng transaction, nên nhật ký không lệch khỏi dữ liệu.
- Xoá là xoá mềm (`deleted_at`). Client tự ẩn mục hết hạn theo `expires_at`, nên hết hạn không cần sự kiện.
- Hàm `purge_old_rows()` chạy mỗi ngày lúc 03:17 UTC bằng `pg_cron` ngay trong Supabase, không tốn CPU của Worker và không dùng Cron Trigger. Hàm xoá hẳn mục đã hết hạn, mục đã xoá mềm quá 30 ngày và sự kiện cũ hơn 30 ngày. Thời gian giữ 30 ngày bằng nhau cho mục đã xoá và sự kiện, nên client bắt kịp trong vòng 30 ngày vẫn thấy `item.deleted` trước khi mục biến mất; thời gian giữ độc lập với `ttl`. Không role nào ngoài chủ hàm và tác vụ cron được gọi hàm này, nên khoá anon không gọi được `rpc/purge_old_rows`.
- `item.created` của một mục đã bị dọn hẳn vẫn còn trong nhật ký tới khi chính sự kiện đó bị dọn; khi đó `GET /events` trả `"item": null` và client bỏ qua sự kiện.
- Mỗi mục và mỗi sự kiện thuộc về một người dùng (`user_id`). `dedupe_key` chỉ duy nhất trong mục của cùng một người (`items_user_id_dedupe_key_key`); migration `20261214000100_contract_items.sql` bỏ ràng buộc toàn cục cũ và giá trị mặc định tạm của `user_id` sau khi Worker mới lên live. Worker dựng mọi đường dẫn PostgREST tới `items` và `events` qua một hàm duy nhất luôn lọc `user_id=eq.<người gọi>`.
- Tín hiệu Realtime không còn đi qua bảng: trigger `events_signal` gửi một broadcast rỗng (sự kiện `signal`) lên topic `u:<signal_topic>` của người sở hữu mục (mục 4.5). Bảng `events` không còn trong publication `supabase_realtime`, và khoá anon không đọc được bảng nào: mọi bảng bỏ quyền của `anon` và `authenticated` và bật RLS không có chính sách. Chỉ khoá service role của Worker đọc và ghi. Project đã tắt khoá anon kiểu JWT cũ; app dùng khoá publishable (`sb_publishable_...`) chỉ để mở kênh Realtime công khai.

### 4.4 Bộ từ vựng

Bộ từ là một bên gửi nội bộ: nó tạo mục `vocab` qua cùng đường với mọi bên gửi khác, nên client không cần biết gì về nó.

```mermaid
flowchart LR
  F[File .xlsx hoặc .json<br/>đã dịch sẵn] --> I[os-widget pack import<br/>chạy trên máy]
  I -->|"POST /packs/{slug}/import"| W[Worker]
  W -->|chuyển nguyên file| P[pack_import<br/>hàm SQL]
  P --> T[(pack_words)]
  P --> TR[(pack_word_translations)]
  CR[Cron Trigger của Worker] -->|chọn từ chưa gửi| T
  CR -->|tạo mục vocab| IT[(items)]
```

Từ nằm trong các gói ngôn ngữ (language pack). Mỗi gói có ngôn ngữ nguồn và các ngôn ngữ đích; mỗi từ của gói có một dòng bản dịch cho mỗi ngôn ngữ đích.

```sql
create table language_packs (
  id            uuid primary key,
  slug          text not null unique,      -- ^[a-z0-9][a-z0-9-]{0,62}$
  name          text not null,
  source_lang   text not null,             -- ^[a-z]{2,3}$
  target_langs  text[] not null,           -- mỗi phần tử ^[a-z]{2,3}$
  status        text not null,             -- draft | published
  sources       jsonb not null,            -- [{"name", "url", "license"}], hiện ở trang gói
  created_at, updated_at
);

create table pack_words (
  pack_id        uuid references language_packs on delete cascade,
  word           text,                     -- viết thường, bỏ khoảng trắng hai đầu
  entry          jsonb,                    -- body vocab không có translations; rỗng tới khi làm giàu xong
  origin         text not null,            -- tên sách hoặc tên API
  enrich_status  text not null,            -- pending | done | failed; done thì phải có entry
  enrich_error   text,
  added_at, updated_at,
  primary key (pack_id, word)
);

create table pack_word_translations (
  pack_id, word,                           -- khoá ngoại tới pack_words, on delete cascade
  lang             text,                   -- ^[a-z]{2,3}$
  status           text not null,          -- pending | done | failed; done thì phải có gloss và meanings
  gloss            text,
  meanings         jsonb,                  -- cùng dạng và cùng số phần tử với entry.meanings
  provider         text,
  error            text,
  reviewed_fields  text[] not null,        -- đường dẫn admin đã sửa, lần dịch lại không ghi đè
  updated_at,
  primary key (pack_id, word, lang)
);

create table settings (
  key   text primary key,
  value jsonb not null                     -- các khoá vocab_* ở bảng dưới
);
```

Schema nằm ở `supabase/migrations/20261124000000_vocab.sql` (`settings`, bản đầu của hai hàm) và `supabase/migrations/20261203000000_language_packs.sql` (ba bảng gói) và `supabase/migrations/20261213000000_pack_import.sql` (các hàm quản lý gói, `pack_import`, bản `vocab_tick` chung trước Giai đoạn 7, và lệnh xoá hàm SQL nạp lô từ cũ; bản gửi theo từng người ở `20261214000000_multi_user.sql`, mục 4.5). Migration gói chuyển mọi dòng của bảng cũ `vocab_words` sang gói `english` ("English", nguồn `en`, đích `{vi}`, `published`, nguồn dữ liệu Free Dictionary API), giữ `entry`, `origin`, `added_at`, `sent_at`, rồi xoá `vocab_words`; số từ hoặc số `context` lệch thì cả migration bị huỷ. Mọi bảng không cấp quyền nào cho `anon` và `authenticated` và bật RLS không có chính sách; mọi hàm chỉ `service_role` (Worker) gọi được. Gỡ từng migration mà không khôi phục cả bản dump: `supabase/rollback/20261203000000_language_packs.down.sql` và `supabase/rollback/20261213000000_pack_import.down.sql` (xem [hướng dẫn](setup-guide.md#6-migration-và-sao-lưu)).

**Hợp đồng dữ liệu của gói.** Plan web app nhiều người dùng và plan nhập gói từ file dựa vào bảng này; plan nào cũng thêm migration của riêng mình với mốc thời gian của riêng mình.

| Bảng, cột hoặc hàm | Ai ghi | Ai đọc |
|---|---|---|
| `language_packs` (thêm `description`, `price_vnd` từ migration `20261214000000_multi_user.sql`) | `pack_create`, `pack_update` (và dòng `english` do migration gói tạo) | bộ gửi, web app |
| `pack_words` (`entry`, `enrich_status`, `enrich_error`, `origin`) | chỉ `pack_import` | bộ gửi, web app |
| `user_word_state` (thay cột `pack_words.sent_at` đã xoá) | `vocab_tick_user`, `user_mark_known`, `item_mark_known` | bộ gửi, trang Thư viện |
| `pack_word_translations` | chỉ `pack_import` (và trigger trên `pack_words` đưa về `pending`) | bộ gửi (qua `pack_word_body`), web app |
| `pack_word_body(pack_id, word)` | migration gói | bộ gửi hiện tại và bộ gửi của plan web app |
| `pack_counts(pack_id)` | migration gói | trang admin của web app, `GET /packs/{slug}` (`os-widget pack status`) |

Quy tắc: `entry` không bao giờ chứa `translations` (bị bỏ ở mọi lần ghi); `entry` đổi thì các bản dịch của từ đó về `pending` và `reviewed_fields` bỏ mọi đường dẫn không còn trong `entry` mới. Hai quy tắc này do trigger trên `pack_words` giữ, nên đúng với mọi bên ghi, không riêng `pack_import`. Bộ gửi chỉ đọc gói `published`, từ `enrich_status = 'done'` và bản dịch `status = 'done'` có `lang` nằm trong `target_langs` của gói. Chỉ plan nhập gói từ file được thêm cột vào ba bảng gói; plan web app không sửa chúng.

- **`pack_word_body(pack_id, word)`** trả body của mục `vocab`: `entry` bỏ khoá `translations`, cộng `"translations": {"<lang>": {"gloss", "meanings", "provider"}}` dựng từ các dòng bản dịch thoả quy tắc trên (`provider` là `null` thì không có khoá). Không có dòng nào thì không có khoá `translations`, nên body giống hệt `entry` đã lưu. Từ lạ hoặc chưa có `entry` thì trả `null`; hàm không xét `enrich_status`, bộ gửi chỉ hỏi từ `done`.
- **`pack_counts(pack_id)`** trả `{"words": {"pending", "done", "failed", "total"}, "translations": {"<lang>": {"pending", "done", "failed"}}}`, đủ mọi trạng thái kể cả số 0; `translations` gồm các ngôn ngữ đích của gói và mọi ngôn ngữ khác đã có dòng. Gói lạ thì trả `null`. Đây là nguồn duy nhất của các số này cho trang admin và lệnh `pack status`.
- **`reviewed_fields`** là các đường dẫn `gloss`, `meanings[N].definition`, `meanings[N].examples[M]` (đếm từ 0), cùng cách đặt tên với lỗi của crate `envelope`.

| Khoá `settings` | Giá trị đã chốt | Ý nghĩa |
|---|---|---|
| `vocab_priority` | `"normal"` | `priority` của mục `vocab`; `normal` làm popup tự mở. |
| `vocab_item_ttl_seconds` | `86400` | `ttl` của mục `vocab` (1 ngày), 1 giây đến 1 năm. |

Bật, tắt gửi và chu kỳ giờ nằm trên dòng của từng người trong `users` (`vocab_enabled`, `interval_minutes`, mục 4.5). Bốn khoá cũ `vocab_enabled`, `vocab_interval_minutes`, `vocab_when_exhausted` và `vocab_last_sent_at` đã bị xoá; giá trị của chúng chuyển sang dòng chủ dự án khi migration chạy.

Giá trị sai kiểu hoặc ngoài khoảng không làm hàm lỗi: hàm dùng giá trị mặc định ở bảng trên và ghi tên khoá vào `warnings` của kết quả.

- **Nhập file là cách duy nhất đưa mục vào gói.** Lệnh nạp từ từ sách và từ điển, route nạp lô từ và hàm SQL ghi của route đó đã bị gỡ (migration `20261213000000_pack_import.sql`). Chủ gói tự chuẩn bị nội dung và bản dịch trong một file `.xlsx` hoặc `.json` theo [định dạng file nhập](pack-import-format.md), mỗi file một chiều dịch, rồi chạy `os-widget pack import` ([hướng dẫn](setup-guide.md#7-nhập-gói-từ-file)). Không còn tra từ điển hay dịch máy. CLI chỉ đổi `.xlsx` sang JSON của định dạng và kiểm bố cục sheet; Worker chuyển nguyên file sang `pack_import` mà không đọc nội dung, vì parse 2.000 mục không vừa 10 ms CPU.
- **`pack_import(p_slug, p_file, p_dry_run)`** là bộ kiểm duy nhất của định dạng nhập. Nó kiểm phần đầu file với gói (`source_lang` bằng của gói, `target_lang` là một trong `target_langs`), từng mục và chữ trùng trong file. Có một lỗi là cả file bị từ chối, không ghi gì, và kết quả nêu mọi lỗi kèm đường dẫn JSON (CLI đổi về ô với file Excel). File hợp lệ thì mỗi mục được xếp `added` (chưa có trong gói), `updated` (`entry` hoặc bản dịch của `target_lang` khác bản đã lưu) hoặc `unchanged`; khoá là `lower(btrim(text))`. Mục đổi ghi `entry`, `origin` và `enrich_status` `done` vào `pack_words`, và dòng bản dịch của `target_lang` với `status` `done`, `provider` rỗng. Mục có trong gói nhưng không có trong file được giữ nguyên; nhập không xoá mục. Khi `entry` của một mục đổi, trigger ở trên đưa bản dịch các ngôn ngữ khác của mục đó về `pending`; số đó là `other_langs_reset` và CLI in một dòng `warning:`. Vì vậy file cho ngôn ngữ đích thứ hai phải lặp lại y nguyên phần nguồn của từng mục. Các lần nhập thật vào cùng một gói chạy lần lượt (khoá advisory). `dry_run` kiểm và đếm như thật nhưng không ghi.
- **Gửi theo chu kỳ bằng Cron Trigger của Worker** `*/5 * * * *` (một trigger, khai báo trong `crates/worker/wrangler.toml`). Mỗi lần chạy, Worker chỉ gọi `POST /rest/v1/rpc/vocab_tick` và ghi một dòng log `vocab.tick status=<status> sent=<n> exhausted_today=<n> not_due=<n>` (không ghi từ). Từ 2026-12-14 hàm gửi theo từng người dùng; cách chọn từ ở mục 4.5. Trước đó một bộ gửi chung đọc các khoá `settings` đã xoá; số đo trên live của bộ gửi chung (chu kỳ 5 phút cho các thẻ cách nhau 300–301 giây, 15 phút cho 899 giây) ở [nghiệm thu server](../plans/261124-1415-m4-vocab/reports/acceptance-server.md).

Hạn mức Cron Trigger ở gói miễn phí: tối đa 5 Cron Trigger mỗi tài khoản, 10 ms CPU mỗi lần chạy, nhịp nhỏ nhất 1 phút. Cron của bộ từ chỉ dùng một trigger. CPU đo được ở mục 8: một số lần chạy vượt 10 ms (isolate lạnh) mà vẫn `ok`. Nếu Cloudflare bắt đầu chặn lần chạy cron vì CPU, cùng hàm `vocab_tick()` được lên lịch bằng `pg_cron` (như `purge_old_rows`) và gỡ Cron Trigger, không phải sửa mã Worker.

### 4.5 Tài khoản, phiên web và gửi theo từng người

Làm ngày 2026-12-13, lên live ngày 2026-12-14 (plan [multi-user-web-app](../plans/261202-1503-multi-user-web-app/plan.md)). Schema ở `supabase/migrations/20261214000000_multi_user.sql` (mở rộng) và `supabase/migrations/20261214000100_contract_items.sql` (thu hẹp); script gỡ của từng file nằm cùng tên ở `supabase/rollback/`.

```sql
create table users (
  id               uuid primary key,
  email            text unique,           -- viết thường; rỗng chỉ với chủ dự án trước owner_bind
  is_owner         boolean not null,      -- đúng một dòng true (chủ dự án, admin)
  timezone         text not null,         -- tên IANA, mặc định UTC
  interval_minutes integer not null,      -- 5 đến 1440, mặc định 60
  vocab_enabled    boolean not null,
  signal_topic     text not null unique,  -- 16 byte ngẫu nhiên dạng hex
  last_sent_at, next_check_at, created_at
);
create table devices        (id, user_id, name, token_hash unique, created_at, last_used_at);
create table login_codes    (user_id primary key, code_hash, expires_at, failed);  -- mỗi người một mã
create table web_sessions   (token_hash primary key, user_id, expires_at, created_at);
create table user_packs     (user_id, pack_id, enabled, acquired_at);              -- thư viện
create table user_word_state(user_id, pack_id, word, last_sent_at, known_at);      -- từ đã gửi, đã thuộc
```

Mọi bảng mới bỏ quyền của `anon` và `authenticated` và bật RLS không có chính sách. Mọi hàm mới là `security invoker` với `search_path = ''` và chỉ `service_role` gọi được; ngoại lệ duy nhất là trigger `events_signal` (`security definer`, để ghi vào `realtime`).

| Hàm | Việc |
|---|---|
| `account_register(email, name, token_hash, code_hash)` | Tạo người dùng và máy; gmail đã có và còn máy thì cần mã hợp lệ, trả `email_taken` hoặc `invalid_code`; tài khoản không còn máy thì nhận máy mới không cần mã, giữ nguyên gói và từ đã gửi. |
| `owner_bind(email)` | Bước operator: gắn gmail cho dòng chủ dự án. Gắn lại cùng gmail không làm gì; gmail khác thì lỗi. |
| `device_user(token_hash)`, `device_delete(token_hash)` | Người dùng của một token máy (ghi `last_used_at` tối đa một lần mỗi ngày); gỡ máy và xoá mọi phiên web của tài khoản. |
| `login_code_issue`, `login_code_check(email, code_hash)` | Cấp mã mới thay mã cũ; kiểm mã, trả người dùng hoặc rỗng cho mọi lỗi. |
| `web_session_start`, `web_session_user`, `web_session_end` | Phiên web. |
| `user_update_settings(user, patch)` | Đổi `vocab_enabled`, `interval_minutes`, `timezone`; giá trị sai lỗi `22023`. Mọi lần đổi xoá `next_check_at`. |
| `store_list`, `store_pack`, `store_counts` | Cửa hàng và trang gói theo góc nhìn của một người. |
| `user_acquire_pack`, `user_set_pack` | Lấy gói miễn phí (`ok`, `not_for_sale`, `not_found`), bật hoặc tắt gói đã có. |
| `user_words(user, filter)`, `user_mark_known`, `item_mark_known` | Từ gần đây và đã thuộc; đánh dấu từ web (chỉ gói đã sở hữu) hoặc từ một thẻ trên Mac. |
| `admin_users()`, `pack_update` | Trang quản trị; `pack_update` nhận thêm `description` và `price_vnd`. |
| `vocab_tick()`, `vocab_tick_user(user, now)` | Gửi theo từng người, bên dưới. |

**Mã đăng nhập.** App xin mã bằng `POST /me/login-code`. Mã là 6 chữ số rút từ `crypto.getRandomValues` (rút lại khi số ngẫu nhiên rơi vào phần dư gây lệch), lưu dạng `sha256(user_id:code)`, sống 5 phút. Mỗi người chỉ có một mã sống; lần sai thứ 5 xoá mã, mã đúng cũng bị xoá sau một lần dùng. Mọi lỗi trả cùng một câu trả lời, nên không đoán được gmail nào có tài khoản qua đăng nhập. Cùng loại mã dùng cho cả đăng nhập web lẫn liên kết Mac thứ hai.

**Phiên web.** `POST /api/login` đổi gmail và mã lấy một token phiên 32 byte, trả trong cookie `wu_session=<token>; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=2592000` (30 ngày). Chỉ bản băm nằm trong `web_sessions`. Đăng xuất xoá phiên; huỷ liên kết một Mac xoá mọi phiên của tài khoản. `purge_old_rows` dọn mã và phiên đã hết hạn.

**Gửi theo từng người.** `vocab_tick()` (cron 5 phút) lấy khoá advisory, rồi gọi `vocab_tick_user` cho tối đa 50 người tới hạn: đang bật gửi, có ít nhất một gói đang bật, `next_check_at` rỗng hoặc đã qua, và đã qua `interval_minutes` từ lần gửi trước (trừ 1 phút bù độ lệch cron). Thứ tự theo `next_check_at` rồi `last_sent_at`, giá trị rỗng trước. `vocab_tick_user` chọn một từ `done` của gói `published` mà người đó sở hữu và đang bật, chưa thuộc, chưa gửi trong ngày địa phương theo `timezone` của người đó; từ chưa gửi bao giờ trước, rồi từ gửi lâu nhất, cùng mức thì ngẫu nhiên; tạo mục `vocab` cho người đó (`dedupe_key` `vocab:<slug>:<từ>:<phút UTC>`), ghi `user_word_state.last_sent_at` và `users.last_sent_at`. Không còn từ thì trả `exhausted_today` và đặt `next_check_at` ở nửa đêm địa phương kế tiếp, nên người đó không chiếm chỗ cho tới hôm sau. Đổi cài đặt, múi giờ, gói hay bỏ đánh dấu đã thuộc đều xoá `next_check_at`.

**Tín hiệu theo từng người.** Mỗi người có một `signal_topic` bí mật. Trigger `events_signal` gọi `realtime.send('{}', 'signal', 'u:' || topic, false)` sau mỗi sự kiện; lỗi gửi chỉ thành cảnh báo, không làm hỏng lần ghi mục. App biết topic qua `GET /me` và join kênh công khai `realtime:u:<topic>`. Payload rỗng, nên lộ topic chỉ cho biết "có gì đó đổi"; vì vậy topic không đổi khi huỷ liên kết.

**Điểm mở rộng.** Route quản trị mới: thêm một biến thể `Route` loại phiên trong `crates/worker/src/lib.rs` và gọi `web::require_admin` đầu handler (trả 403 cho người không phải chủ dự án). Trang quản trị mới: thêm file trong `web/` và một mục vào `NAV` của `web/assets/session.js` (mục `admin` chỉ hiện khi `is_admin`). Đường dẫn API mới ngoài `/api/*` phải thêm vào `run_worker_first`. Trang nhập gói trên web ([follow-up](../plans/261202-1503-multi-user-web-app/followup-pack-import-web-page.md)) dùng đúng các điểm này. Thanh toán sau này chỉ cần ghi `user_packs`.

## 5. Giao thức đồng bộ

```mermaid
sequenceDiagram
  participant P as Bên gửi
  participant W as Worker
  participant DB as Supabase
  participant C as App
  P->>W: POST /items
  W->>DB: insert items (trigger ghi events)
  DB-->>C: Realtime: broadcast rỗng trên topic của người dùng
  C->>W: GET /events?since=cursor
  W-->>C: sự kiện + mục
  C->>C: áp dụng, lưu cursor, mở popup, reload widget
  C->>W: PATCH /items/{id} (đã đọc)
  W->>DB: update items (trigger ghi events)
  DB-->>C: Realtime tới các máy khác
```

- **Cursor** là `seq` của sự kiện cuối cùng client đã áp dụng, lưu bền trên máy.
- **Khi nào fetch.** Khi nhận tín hiệu Realtime, khi Realtime kết nối lại, khi máy thức dậy, khi mạng trở lại, và theo chu kỳ poll dự phòng. Supabase không phát lại sự kiện Realtime bị lỡ, nên tín hiệu chỉ là gợi ý; nguồn chân lý là `GET /events`.
- **Áp dụng sự kiện là idempotent.** Áp dụng lại một sự kiện không đổi kết quả. Client vì vậy có thể fetch chồng lấn mà không sinh mục trùng.
- **Khe hở thứ tự.** Hai transaction ghi đồng thời có thể commit không theo thứ tự `seq`, khiến client bỏ sót một sự kiện. Lưu lượng ghi của hệ thống này rất thấp nên hiếm gặp; để chắc chắn, client fetch lùi cursor một khoảng nhỏ và đối chiếu định kỳ với `GET /items`.
- **Máy ngoại tuyến lâu.** Sự kiện chỉ được giữ 30 ngày (mục 4.3). Máy ngoại tuyến lâu hơn sẽ thiếu sự kiện ở đầu nhật ký, nên phải dựa vào đối chiếu với `GET /items` để bỏ các mục đã bị xoá hoặc đã bị dọn, rồi tiếp tục từ `seq` mà `GET /items` trả về.
- **Thao tác của người dùng.** Đã đọc và xoá được áp dụng ngay vào kho cục bộ, đồng thời đưa vào một hàng đợi gửi đi. Hàng đợi được gửi lại cho tới khi thành công. Cả hai thao tác đều idempotent; xoá thắng đã đọc.

## 6. Client macOS

Một app và một widget extension, cùng một Xcode project.

| Thành phần | Trách nhiệm |
|---|---|
| Sync engine | Giữ kết nối Realtime, fetch sự kiện, poll dự phòng, giữ cursor, gửi hàng đợi thao tác. |
| Kho cục bộ | Danh sách mục và trạng thái, lưu trong vùng dùng chung giữa app và widget. |
| Status item | Icon Sẻ trên thanh menu với sáu trạng thái, dấu báo chưa đọc, mở danh sách khi bấm. |
| Popup | Một panel duy nhất dưới icon cho mục mới, mở đầu bằng lời chào, tự đóng sau 30 giây (có thanh đếm ngược), dừng đếm khi chuột ở trong. Quyết định có mở hay không dựa trên `priority`, cài đặt theo từng `kind`, chế độ yên lặng và việc danh sách có đang mở. |
| Card renderer | Bảng ánh xạ `kind` sang view; `generic` render theo block; loại lạ render dự phòng. |
| Widget extension | Đọc kho dùng chung, hiện các mục mới nhất, nút đã đọc và xoá qua AppIntent. |

Chi tiết đáng lưu ý:

- **App là tiến trình duy nhất gọi mạng.** Widget không gọi server. App ghi kho dùng chung rồi yêu cầu WidgetKit làm mới, và chỉ yêu cầu khi nội dung widget thực sự đổi để tiết kiệm hạn mức làm mới.
- **Nút trong widget** cập nhật kho dùng chung và thêm vào hàng đợi; app gửi hàng đợi lên server.
- **Phát âm** phát `audio_url` nếu có, không thì đọc `word` bằng bộ đọc của hệ thống (`AVSpeechSynthesizer`). Chỉ đặt nút phát âm ở popup và danh sách; phát âm thanh từ widget có nhiều báo cáo lỗi. Đã làm ở Giai đoạn 4, xem "Thẻ từ vựng đã làm (Giai đoạn 4)" bên dưới.
- **Chạy khi đăng nhập** bằng `SMAppService`. App là agent (`LSUIElement`), không có icon Dock.
- **Mã dùng chung** (kiểu envelope, kho, view thẻ) tách thành một Swift package cục bộ để widget, app và bản iPhone sau này dùng lại.
- **Không gọi dồn khi server lỗi.** Circuit breaker mở sau 5 vòng sync hỏng liên tiếp khi máy có mạng, nghỉ 30 giây gấp đôi sau mỗi vòng thử hỏng tới tối đa 15 phút, nhân jitter ±20%, rồi chạy đúng một vòng thử; 401 hoặc 403 dừng mọi vòng tự động cho tới khi đổi cấu hình (thử lại mỗi 30 phút); `Retry-After` của 429 hoặc 503 làm nghỉ ít nhất bằng giá trị đó, chặn ở 15 phút. Mỗi request tới Worker lấy một token của bucket 20 request, rồi 1 request mỗi 6 giây; Realtime nối lại có jitter và tối đa 20 lần mở socket mỗi giờ. Circuit đang mở được báo là `serverUnreachable` ngay, kèm giờ thử lại và nút "Thử lại ngay". Bảng trạng thái và chuỗi thấy thật ở [hướng dẫn](setup-guide.md#3-app-báo-gì-khi-lỗi).

### App thanh menu đã làm (Giai đoạn 2)

- **Vị trí mã.** `apps/macos/`: project sinh bằng XcodeGen từ `project.yml` (không commit `.xcodeproj`), target app `OSWidget` (bundle `local.oswidget.app`) trong `App/`, và Swift package cục bộ `OSWidgetKit` chứa cấu hình, mô hình, kho, sync engine, view thẻ và chính sách popup để widget và bản iPhone sau này dùng lại. Package không có phụ thuộc ngoài.
- **Ký và quyền.** Personal Team `22LZWPB3XL`, đặt một lần ở `DEVELOPMENT_TEAM` trong `project.yml`. App Sandbox, `network.client`, App Group `22LZWPB3XL.os-widget` (suy ra từ Team ID). Cài bằng build Release với `-allowProvisioningUpdates` rồi copy vào `/Applications`; chạy khi đăng nhập bằng `SMAppService` (app tự đăng ký ở lần chạy đầu).
- **Cấu hình.** URL Worker, URL Supabase và khoá publishable lưu trong `UserDefaults` của app; token của máy lưu trong Keychain (service `local.oswidget.app`). Từ Giai đoạn 7, Cài đặt chỉ hỏi URL Worker và gmail; token đến từ lúc liên kết, URL và khoá Supabase từ `GET /me` (xem "Tài khoản, bản dịch và Đã thuộc" bên dưới).
- **Kho cục bộ.** Một file `store.json` trong group container `22LZWPB3XL.os-widget` (`StoreLocation.appGroup`), ghi lại sau mỗi thay đổi: mục, cursor, hàng đợi thao tác, cài đặt popup, lần đối chiếu cuối. Tên file riêng nên không đụng dữ liệu của app thử nghiệm A dùng chung container. Chỉ app ghi `store.json`; widget không ghi kho mà để thao tác vào hộp thư riêng (xem "Widget đã làm (Giai đoạn 3)" bên dưới), nên không cần phối hợp ghi giữa hai tiến trình. Vị trí này theo nhánh "A đạt", đã được kiểm ngày 8 (2026-11-30, xem §9).
- **Realtime.** Client kênh Phoenix tự viết trên `URLSessionWebSocketTask` (không dùng `supabase-swift`), join kênh công khai `realtime:u:<signal_topic>` bằng khoá publishable và coi mỗi broadcast `signal` trên đúng topic đó là một tín hiệu (trước Giai đoạn 7 là `postgres_changes` `INSERT` trên `events`). Chưa có topic thì không mở socket. Tín hiệu chỉ kích hoạt một vòng sync, không mang dữ liệu. Heartbeat 25 giây; mất kết nối thì nối lại với thời gian chờ tăng dần từ 1 giây tới tối đa 60 giây.
- **Vòng sync.** Gửi hàng đợi trước, rồi `GET /events` từ `cursor - 20` theo trang 100 (lùi 20 để bắt sự kiện commit muộn; áp dụng lại là idempotent), rồi đối chiếu đầy đủ bằng `GET /items` khi lần trước đã quá 6 giờ hoặc cursor không hợp lệ. Kích hoạt bởi tín hiệu Realtime, poll mỗi 5 phút, mạng có lại (`NWPathMonitor`), máy thức dậy, thao tác mới trong hàng đợi và đổi cấu hình.
- **Hàng đợi thao tác.** Đã đọc và xoá áp dụng ngay vào kho rồi xếp hàng. 2xx và 404 là xong (404: mục đã bị xoá ở nơi khác hoặc đã dọn); 408, 429, 5xx và lỗi mạng thử lại sau; 401 và 403 dừng gửi, giữ hàng đợi tới khi đổi token; mã 4xx khác bỏ thao tác. Mục đã xoá không nhận thao tác nào nữa.
- **Popup.** `NSPanel` `.nonactivatingPanel` mở bằng `orderFrontRegardless()`, không thành key window (cấu hình của thử nghiệm C). Log `popup.shown id=… others=… latency_ms=…` tính từ `created_at` của mục; lý do không hiện ghi `popup.suppressed reason=…`. Popup và danh sách đọc thông báo qua `AnnouncementReader`: kho giữ vài thông báo gần nhất, nên các thông báo đến trong cùng một lượt (một vòng sync và một lần nhắc nhở bắn) được gộp thành một lô như một vòng sync có nhiều mục, không mất cái nào.
- **Log.** `os.Logger` subsystem `local.oswidget.app` (category `sync`, `store`, `popup`, `login`, `model`, `audio` từ Giai đoạn 4 và `reminder` từ nhắc nhở cục bộ), chỉ ghi id, `seq`, mã trạng thái và trạng thái, không ghi token hay nội dung mục.

### Widget đã làm (Giai đoạn 3)

- **Target.** `OSWidgetWidget` (extension `com.apple.widgetkit-extension`, bundle `local.oswidget.app.widget`) trong `apps/macos/Widget/`, nhúng vào app `What's up.app` (target `OSWidget`) và khai báo trong `apps/macos/project.yml`. Hai widget: `OSWidgetItems` (`WidgetKind.items`, tên hiển thị "What's up", cỡ nhỏ, vừa và lớn) và `OSWidgetVocab` (`WidgetKind.vocab`, "Từ của giờ này", cỡ nhỏ và vừa); xem "Giao diện What's up" bên dưới. Entitlement: App Sandbox và cùng App Group `22LZWPB3XL.os-widget`, không có `network.client`.
- **Nội dung.** Widget đọc `store.json` trong group container, hiện mục mới nhất trên cùng: 1 mục ở cỡ nhỏ, 3 ở cỡ vừa, 6 ở cỡ lớn (`WidgetSize` trong `OSWidgetKit`), đầu widget có số chưa đọc. Mỗi `kind` có bố cục rút gọn (`CompactCardView`); loại chưa có bố cục hiện `title` và `summary`. Dòng chi tiết của bố cục rút gọn hiện chữ đọc được của markdown trong nội dung (`Markdown.plainText`: bỏ ký hiệu, giữ chữ, liên kết hiện nhãn, ảnh hiện chữ thay thế); tiêu đề block `heading` và `summary` giữ nguyên văn. Bố cục rút gọn của `vocab` có từ Giai đoạn 4. Mục đã đọc làm mờ và mất dấu tích. Chạm vào thân mục mở danh sách với mục đó (deep link `whatsup://item/<id>`).
- **Hộp thư thao tác.** Nút đã đọc và xoá là `MarkItemReadIntent` và `DeleteItemIntent` (`apps/macos/Widget/ItemIntents.swift`). Intent ghi mỗi thao tác thành một file `<uuid>.json` trong thư mục `inbox` cạnh `store.json` (ghi vào file `.tmp-` rồi đổi tên, nên nhiều bên ghi và app đọc cùng lúc không cần khoá); xem `ActionInbox` trong `OSWidgetKit`. Chỉ app xoá file, sau khi áp dụng vào kho. `InboxWatcher` (`apps/macos/App/Widget/`) theo dõi thư mục và rút hộp thư (`ItemStore.drain`), rồi thao tác đi vào hàng đợi gửi lên server như thao tác trong app. Nhờ vậy widget cập nhật ngay cả khi app đã thoát (đo được: `unread` trong timeline đổi sau khoảng 30 ms) và thao tác được gửi khi app chạy lại.
- **Chính sách reload.** `WidgetReloadPolicy` (`OSWidgetKit`) và `WidgetReloader` (`apps/macos/App/Widget/`): app chỉ gọi `reloadTimelines(ofKind:)` khi ảnh chụp nội dung widget (có cả thao tác đang chờ trong hộp thư) khác lần trước, không quá một lần mỗi 5 giây. Thay đổi tới quá sớm được giữ lại và trả lời bằng một reload sau khi đủ 5 giây với ảnh chụp mới nhất. Vòng sync không đổi gì không gây reload. Mỗi lần bấm nút gây khoảng 2 reload (một ngay sau khi rút hộp thư, một sau khoảng 5 giây khi sync áp lại trạng thái từ server).
- **Log đếm.** Subsystem `local.oswidget.app`, category `widget`, mức `notice`: `widget.reload n_today=<n> reason=<first|changed|trailing> gap_ms=<ms>` mỗi yêu cầu của app, `widget.timeline family=… items=… unread=… top=…` mỗi lần widget dựng timeline, `widget.intent action=<read|delete> id=…` và `widget.inbox_drained count=…`. `n_today` về 0 lúc nửa đêm theo giờ máy và khi app chạy lại (dòng đầu sau đó ghi `n_today=1`), nên đếm bằng `scripts/widget-reload-count.sh`, không dùng `n_today`. Log không ghi token hay nội dung mục. `log show` không giữ dòng `info` và có khoảng trống khi máy ngủ, nên đếm một ngày dùng `log stream` ghi ra file ngoài repo, lọc theo tiến trình `OSWidget*` (`swift test` ghi cùng subsystem).
- **Nghiệm thu.** `scripts/acceptance-widget.sh` (`2`, `read`, `delete`, `offline`, `reload`, `checklist`, `day`, `all`); đầu ra ở [báo cáo nghiệm thu](../plans/261124-1415-m3-widget/reports/acceptance.md) và [đếm một ngày](../plans/261124-1415-m3-widget/reports/reload-day.md).

### Thẻ từ vựng đã làm (Giai đoạn 4)

- **Thẻ đầy đủ.** `VocabCardView` (`OSWidgetKit`, `Cards/`) dùng cho popup và danh sách: dòng đầu là từ, phiên âm, từ loại và nút phát âm (phiên âm và từ loại xuống dòng thứ hai khi từ dài); rồi tối đa 3 nghĩa đánh số, mỗi nghĩa tối đa 1 ví dụ; câu ngữ cảnh; "Đồng nghĩa" và "Trái nghĩa" (ẩn khi rỗng); nguồn và thời gian. Mọi chữ hiện nguyên văn, không đọc như markdown hay HTML. Kiểu dữ liệu là `VocabContent` (`ItemContent.vocab`).
- **Phát âm.** `Pronouncer` (`Cards/Pronunciation.swift`) chỉ phát khi người dùng bấm nút (FR-7), và bấm nút không đánh dấu đã đọc. Có `audio_url` mà `URLPolicy` cho tải (HTTPS, có host) thì phát bằng `AVPlayer`; không thì đọc từ bằng `AVSpeechSynthesizer`. File không tải được, lỗi khi phát hoặc sau 5 giây chưa phát thì chuyển sang bộ đọc. Mỗi lúc chỉ phát một từ. Log category `audio`: `pronounce.play source=audio|speech` và `pronounce.fallback reason=load|play|timeout`, không ghi từ hay URL.
- **Widget.** `CompactVocabView` (`Cards/Compact/`): dòng từ, phiên âm và từ loại, rồi nghĩa đầu (tối đa 2 dòng); còn dòng thì thêm ví dụ đầu, tối đa 3 từ đồng nghĩa và câu ngữ cảnh (tối đa 2 dòng). Không có nút phát âm.
- **Nghiệm thu.** PRD §10.5 với thẻ do cron gửi và thẻ publish tay, ở [báo cáo nghiệm thu](../plans/261124-1415-m4-vocab/reports/acceptance.md).

### Giao diện What's up

Làm lại ngày 2026-11-30. Chỉ đổi phía client; server, envelope và đồng bộ không đổi. Tên hiển thị "What's up" xuất hiện ở `CFBundleDisplayName`, tiêu đề cửa sổ, tên widget và chữ trong app. Mọi định danh kỹ thuật giữ nguyên: bundle id `local.oswidget.*`, mục Keychain, App Group, module `OSWidgetKit`, project, target, scheme, module app và tiến trình `OSWidget`. Riêng file app đổi thành `What's up.app` (`PRODUCT_NAME` của target `OSWidget`, giữ `EXECUTABLE_NAME` và `PRODUCT_MODULE_NAME` là `OSWidget`) để Login Items hiện "What's up"; app đăng ký lại mục đăng nhập một lần khi đường dẫn bundle đổi. Token và dữ liệu widget giữ nguyên qua bản cập nhật.

- **Bảng màu.** `OSWidgetKit/Theme/`: `Palette` (năm bảng `mist`, `matcha`, `ocean`, `dusty`, `lavender`, mỗi bảng có biến thể sáng và tối), `PaletteSchedule` và `AuroraBackground`. `PaletteSchedule.slotStartHours` là 5, 9, 13, 17, 20 (khung 20–05 qua nửa đêm); thứ tự năm bảng được xáo trộn theo ngày với hạt giống là ngày nên mọi tiến trình (app và widget) ra cùng kết quả. `ThemeClock` (`App/ThemeClock.swift`) giữ bảng màu hiện tại cho app, đặt timer tại lần đổi kế tiếp và làm mới khi máy thức dậy, đổi giờ hoặc đổi múi giờ.
- **Icon Sẻ.** `SparrowGeometry` giữ hình vẽ duy nhất của Sẻ trên lưới 24 × 24 (thân, mỏ, đuôi, chân; mắt và cánh khoét thủng; các dấu "z", "!" và hai vạch hót), dùng chung cho `SparrowIconRenderer` (template image 22 pt trên thanh menu), `SparrowShape` (khối đặc tô màu ink ở popup, danh sách, cửa sổ và widget) và `scripts/render-app-icon.swift` (app icon trên nền "Trà xanh"); `MenuBarIconState` chọn một trong sáu trạng thái theo mức ưu tiên: cần xử lý, mất kết nối, có tin mới, yên lặng, chưa đọc, idle. Mỗi lần đổi trạng thái `SparrowAnimation` chạy một animation 30 khung/giây, không quá 2 giây: có tin thì nhảy hai lần và hót, chưa đọc thì chấm bật ra, yên lặng thì ngồi xuống nhắm mắt và thả một chữ "z", mất kết nối thì quay nhìn sang trái rồi mờ đi một nửa, cần xử lý thì lắc kèm dấu "!". `IdleBlinkSchedule` chớp mắt idle một lần mỗi 120 đến 180 giây; `MenuBarIconAnimator` (`App/MenuBar/`) không chạy animation nào khi Reduce Motion bật. Icon là template image nên theo màu thanh menu.
- **Popup.** `Greeting` (`Popup/`) chọn lời mở đầu ngẫu nhiên không lặp lần trước và dòng theo loại nội dung; `PopupContentView` vẽ dải chào theo bảng màu hiện tại và thanh đếm ngược. Không đổi: không lấy focus, một popup, đóng popup không đánh dấu đã đọc.
- **Danh sách.** `ListExpansion` (`MenuBar/`) quyết định mục nào mở rộng: mục mới nhất luôn mở (`ExpandedItemCard`, nội dung cao tối đa 320 pt, dài hơn thì có "Xem tiếp trong cửa sổ lớn"), mục khác mở tại chỗ và có thể mở nhiều mục. Mở rộng một mục đang thu gọn, mở liên kết của nó hoặc mở nó trong cửa sổ lớn đánh dấu đã đọc; mục mới nhất mở sẵn không tự đọc.
- **Cửa sổ lớn.** `DetailWindowController` và `DetailSelection` (`App/Detail/`, `Detail/`): mở từ nút ⤢, nhấp đúp mục mở rộng hoặc dòng "Xem tiếp trong cửa sổ lớn"; chuyển mục bằng nút trước/sau và ↑/↓; Esc đóng; khung cửa sổ nhớ qua `setFrameAutosaveName`. Mục đang hiện được đánh dấu đã đọc; khi nó bị xoá thì mục lân cận thay vào.
- **Widget.** Aurora: nền `AuroraBackground` theo bảng màu của từng entry. `WidgetTimeline` tạo entry ở hiện tại, ở mỗi lần mục hết hạn trước lần đổi bảng màu kế tiếp và ở chính lần đổi đó, nên màu đổi đúng giờ mà không cần app reload (khoảng năm timeline một ngày). Khi hệ thống làm mờ hoặc nhuộm màu widget (`widgetRenderingMode`), chữ và nút dùng màu chính của hệ thống và Sẻ, số đếm được đánh dấu `widgetAccentable`.
- **Deep link.** `whatsup://item/<id>` (`DeepLink` trong `OSWidgetKit`; scheme khai báo ở `CFBundleURLTypes` trong `project.yml`). Chỉ nhận đúng dạng scheme, host `item` và một đoạn path là id; mọi URL khác bị bỏ qua. `AppDelegate` mở danh sách và mở rộng mục đó (đánh dấu đã đọc nếu nó đang thu gọn); id không có trong danh sách chỉ mở danh sách. Widget dùng `Link` cho từng hàng và `widgetURL` cho cỡ nhỏ.

### Nhắc nhở cục bộ

Làm ngày 2026-12-02. Người dùng tạo nhắc nhở ngay trên Mac; nhắc nhở chỉ bắn trên máy đó, không đi qua server, envelope hay giao thức đồng bộ. Nghiệm thu ở [báo cáo nghiệm thu](../plans/261201-1150-local-reminders/reports/acceptance.md).

- **Định nghĩa.** `Reminder` và `ReminderSettings` (`OSWidgetKit/Reminders/Reminder.swift`) lưu trong `reminders.json` cạnh `store.json` trong group container (`ReminderStore`); chỉ app ghi file này, ghi lại sau mỗi thay đổi. Mỗi nhắc nhở có tiêu đề một dòng, nội dung markdown (có thể rỗng), bật/tắt và một lịch: mỗi N phút dùng máy (`active_use`, 1 đến 480 phút) hoặc một giờ trong ngày với các thứ trong tuần (`daily`). Đọc file khoan dung: một nhắc nhở hỏng hay loại lịch lạ bị bỏ, thiếu `settings` thì lấy mặc định; file không đọc được thì bắt đầu rỗng (`reminder.file_corrupt`).
- **Dòng trong danh sách và widget.** Mỗi lần bắn, `ItemStore.fireReminders` thay dòng của mỗi nhắc nhở đến hạn bằng một `Item` `kind: notification`, `source` "Nhắc nhở", id `local-reminder-<uuid>` (`Item.localReminderPrefix`), mới nhất và chưa đọc; mỗi nhắc nhở chỉ có một dòng. Dòng để `summary` rỗng và đặt nội dung chỉ trong `body.text` (không có `body` khi nội dung rỗng), nên nội dung hiện đúng một lần ở popup, danh sách, cửa sổ chi tiết và widget, còn nhắc nhở không có nội dung chỉ hiện tiêu đề. Các nhắc nhở đến hạn cùng một lúc được lưu một lần và báo một lần, như một vòng sync báo các mục mới: popup hiện một mục và đếm các mục còn lại. Id server là UUID nên không bao giờ trùng tiền tố này.
- **Quy tắc kho.** Đối chiếu đầy đủ (`replaceAll`) giữ nguyên các dòng cục bộ và không để danh sách server thay chúng. Đã đọc và xoá trên dòng cục bộ, từ danh sách hay từ widget qua hộp thư, áp dụng thẳng vào kho và không bao giờ vào hàng đợi, nên không có request nào tới Worker. Dòng đã xoá ẩn tới lần bắn sau. Sửa tiêu đề hay nội dung trong Cài đặt đổi dòng tại chỗ (giữ trạng thái đọc); xoá nhắc nhở thì dòng của nó mất.
- **Thời gian dùng máy.** `ActiveUseClock` đếm riêng cho từng nhắc nhở theo thời gian dùng máy, trên `ContinuousClock` nên đổi giờ hệ thống không cộng hay trừ thời gian dùng. `ReminderRunner` (`App/Reminders/`) tick mỗi 30 giây và đọc thời gian không có input từ `CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: ~0)` (`ActiveUseClock.systemIdleSeconds()`, chạy được trong App Sandbox, không hỏi quyền). Bộ đếm tạm dừng khi khoá màn hình (`com.apple.screenIsLocked`), tắt màn hình và ngủ máy, và chỉ chạy lại khi mọi lý do đã hết, nên màn hình khoá sáng lên không được tính là dùng máy. Phòng khi thông báo mở khoá bị mất, ở mỗi tick mà khoá màn hình là lý do tạm dừng duy nhất, app đọc trạng thái khoá của phiên (`CGSessionCopyCurrentDictionary`, đọc được trong App Sandbox; `LockFallback`); hai tick liền nhau đọc được là không khoá thì gỡ lý do khoá như khi có thông báo. Phiên không ở console được coi là đang khoá. Không có input hoặc tạm dừng ít nhất bằng **ngưỡng nghỉ** (mặc định 5 phút, 1 đến 60) là một lần nghỉ: mọi bộ đếm về 0, lần bắn sau tính từ lúc quay lại. Nhắc nhở mới, vừa bật hay vừa sửa bắt đầu từ 0 và chỉ tính thời gian dùng máy từ lúc được thêm hay sửa, kể cả khi lúc đó nằm giữa hai tick; các nhắc nhở khác giữ nguyên bộ đếm. Khi còn ít nhất một nhắc nhở loại này đang bật, app giữ một activity chống App Nap (`userInitiatedAllowingIdleSystemSleep`), không chặn màn hình hay máy ngủ.
- **Giờ trong ngày.** Bắn ở mỗi giờ hẹn đúng thứ, nhiều nhất một lần; một timer đặt đúng giờ kế tiếp và đặt lại sau mỗi lần bắn, khi thức, đổi giờ hay đổi múi giờ. Giờ hẹn bị lỡ khi máy ngủ được bắn bù một lần lúc thức nếu trễ không quá **cửa sổ nhắc bù** (mặc định 60 phút, 0 đến 240; 0 là không nhắc bù). Lúc máy thức, timer trễ tới 60 giây (`ReminderScheduler.onTimeSeconds`) vẫn tính là đúng giờ dù cửa sổ là 0; giờ qua trong lúc ngủ chỉ theo cửa sổ. App không bắn bù giờ đã qua khi app chưa chạy.
- **Popup.** Dòng cục bộ có công tắc popup riêng (`Item.popupKey` là `PopupKey.localReminders`, còn mục server là `.kind(<kind>)`), lưu ở trường riêng `reminders_enabled` của `popup_settings` trong `store.json`, tách khỏi `disabled_kinds` của các kind server, nên không kind server nào, kể cả tên `reminder`, dùng chung công tắc này. File cũ chưa có trường này mà có `reminder` trong `disabled_kinds` được chuyển sang `reminders_enabled = false` khi đọc. Công tắc hiện là mục "Nhắc nhở" trong "Popup tự mở" của menu trạng thái; mục `notification` không chặn nhắc nhở. Chế độ yên lặng chặn popup nhưng dòng vẫn được làm mới.
- **Cài đặt.** Tab "Nhắc nhở" của cửa sổ Cài đặt (`App/Settings/RemindersSettingsView.swift`): danh sách với công tắc, sửa và xoá, sheet thêm/sửa, hai ngưỡng. Thay đổi có hiệu lực ngay, không cần chạy lại app.
- **Log.** Category `reminder` (`App/Reminders/ReminderRunner.swift`, dòng chữ do `ReminderDiagnostics` tạo): `reminder.fired kind=<interval|daily> id=<uuid>` mỗi lần bắn; `reminder.changed id=<uuid> enabled=<bool> kind=<interval|daily>` khi một nhắc nhở được thêm hay sửa (kể cả bật/tắt), `reminder.removed id=<uuid>` khi xoá, `reminder.settings break_min=<n> catchup_min=<n>` khi đổi ngưỡng; `reminder.pause reason=<lý do> reasons=<các lý do còn lại> idle_s=<n>` và `reminder.resume reason=<lý do> reasons=<…> counting=<bool>` khi khoá/mở khoá, tắt/bật màn hình, ngủ/thức; `reminder.heartbeat paused=<bool> reasons=<…> tracked=<n> max_elapsed_s=<n>` mỗi tick, ở mức `.info` mỗi tick thứ 10 (khoảng 5 phút) và `.debug` ở các tick khác; `reminder.resume_fallback reason=screenLocked` khi trạng thái phiên gỡ một lần khoá mà không có thông báo mở khoá; `reminder.tick_late gap_s=<n>` khi tick trễ quá 90 giây mà không có tạm dừng từ tick trước (một tick chạy giữa `willSleep` và lúc ngủ thật không xoá dấu tạm dừng, nên một lần ngủ không bị báo là tick trễ); và `reminder.read_failed`, `reminder.file_corrupt`, `reminder.write_failed`, `reminder.directory_failed`, `reminder.location_unavailable` khi lỗi file. Log không ghi tiêu đề hay nội dung.

### Tài khoản, bản dịch và Đã thuộc (Giai đoạn 7)

- **Liên kết.** Tab "Kết nối" của Cài đặt có ô URL Worker và mục "Tài khoản". Chưa liên kết: nhập gmail (kiểm cùng quy tắc với Worker), bấm "Liên kết máy này"; gmail đã có tài khoản thì hiện ô mã và câu "Gmail này đã có tài khoản. Nhập mã từ máy Mac đã liên kết." Liên kết xong, app lưu token vào Keychain, xoá mục đã đồng bộ, hàng đợi và cursor của tài khoản trước, lưu tài khoản (`email`, `signal_topic`) trong `store.json` rồi chạy một vòng sync. Đã liên kết: hiện gmail, "Mã đăng nhập web" và "Huỷ liên kết".
- **Mã đăng nhập web.** `LoginCodeView` (mở từ Cài đặt hoặc mục "Mã đăng nhập web…" của menu trạng thái) xin mã mới mỗi lần mở, hiện mã, đếm ngược 5 phút, có "Sao chép" và "Lấy mã mới".
- **`GET /me`.** Chạy ở cuối vòng sync đầu, mỗi vòng đối chiếu đầy đủ và vòng đầu sau khi đổi cấu hình. Kết quả cập nhật tài khoản và URL, khoá Supabase; topic đổi thì Realtime chạy lại. Múi giờ của tài khoản khác `TimeZone.current` thì app gửi `PATCH /me`.
- **401.** Một 401 ở bất kỳ request nào của máy xoá token khỏi Keychain và tài khoản đã lưu; trạng thái thành "Máy này chưa liên kết hoặc đã bị huỷ liên kết". "Huỷ liên kết" gọi `DELETE /me/device` (cố gắng, không hỏi lại), rồi làm như vậy.
- **Bản dịch.** Server gửi mọi bản dịch trong `body.translations`. `VocabDisplay.resolve` chọn theo khoá `translation_lang` trong `UserDefaults` của App Group (mặc định `system`, tức ngôn ngữ đầu tiên của máy); không có bản dịch hợp lệ cho ngôn ngữ đó thì hiện nghĩa gốc. App và widget đọc cùng một khoá. Chọn ở picker "Ngôn ngữ dịch" của tab "Từ vựng".
- **Đã thuộc.** Nút "Đã thuộc" ở thẻ mở rộng, cửa sổ lớn và popup (chỉ với thẻ `vocab` từ server). Bấm thì đánh dấu đã đọc và xếp thao tác `known` vào hàng đợi (`POST /items/{id}/known`); 404 thì báo "Không đánh dấu được từ này".

### Chia sẻ dữ liệu giữa app và widget

Phương án chính là App Group với định danh có tiền tố Team ID, dạng mà Apple mô tả là không cần đăng ký trên trang Developer. Thử nghiệm A ngày đầu cho thấy App Group dạng `<TeamID>.os-widget` dùng được giữa app và widget khi ký bằng Personal Team miễn phí, và Xcode không nhúng provisioning profile nào. Lần kiểm ngày 8 (2026-11-30) cho thấy app còn chạy và widget còn đọc App Group sau 8 ngày ([roadmap.md](roadmap.md#giai-đoạn-0-kiểm-chứng)). Nếu không được, widget lấy ảnh chụp từ app qua HTTP trên localhost.

## 7. Bảo mật

| Tài sản | Bảo vệ |
|---|---|
| Nội dung các mục | Chỉ đọc được qua Worker với token máy hoặc phiên web của chính người sở hữu. |
| Quyền publish | Token publish riêng; lộ token này không lộ nội dung. |
| Khoá service role của Supabase | Chỉ nằm trong secret của Worker. |
| Khoá publishable của Supabase trong app | Không đọc được bảng nào; chỉ mở kênh Realtime công khai. |
| Token máy | Lưu trong Keychain của Mac; server chỉ giữ SHA-256. Script lấy token riêng bằng `scripts/new-device-token.sh`. |
| Mã đăng nhập và phiên web | Server chỉ giữ SHA-256 (mã băm kèm id người dùng). Mã sống 5 phút, 5 lần sai là mất; cookie phiên `HttpOnly`, `Secure`, `SameSite=Lax`. |
| Topic tín hiệu | Bí mật, mỗi người một topic; payload rỗng nên lộ topic chỉ lộ "có gì đó đổi". |

Ghi chú bảo mật của tài khoản:

- **Gmail không được xác thực, có chủ đích.** Ai cũng tạo được tài khoản với một gmail chưa có tài khoản. Gmail đã có tài khoản chỉ thêm được máy bằng mã từ một máy đã liên kết, nên gõ gmail của người khác không chiếm được tài khoản. Hệ quả chấp nhận được: một người có thể giữ trước gmail của người khác.
- **Mã dùng cho cả web lẫn liên kết Mac.** Một mã bị nhìn trộm có thể dùng để liên kết một Mac lạ, và token máy không hết hạn. Web không có danh sách máy; operator gỡ máy lạ bằng SQL ([hướng dẫn §8](setup-guide.md#8-tài-khoản-web-và-vận-hành)). Huỷ liên kết một Mac cũng đăng xuất mọi phiên web của tài khoản.
- **Origin.** Mọi route `/api/` ghi cần `Origin` đúng bằng `WEB_ORIGIN`; cookie `SameSite=Lax` chặn thêm request ghi từ trang khác.
- **Không giới hạn tần suất riêng** ngoài giới hạn 5 lần sai của mã và lớp chống lạm dụng của Cloudflare. Người dùng chưa bật gói nào không chiếm chỗ trong lần chạy cron.

Nội dung do bên gửi cung cấp được coi là dữ liệu: markdown không được render HTML thô, liên kết chỉ mở khi người dùng bấm, ảnh chỉ tải qua HTTPS.

## 8. Hạn mức miễn phí

| Tài nguyên | Hạn mức | Mức dùng ước tính |
|---|---|---|
| Worker, request | 100.000 mỗi ngày | Vài trăm mỗi ngày |
| Worker, CPU | 10 ms mỗi request hoặc mỗi lần chạy cron | Đo trên Worker Rust đã deploy (hai lần, 140–147 request mỗi endpoint): `POST /items` p50 2 ms, p99 11 ms; `GET /events` (5 sự kiện mỗi lần) p50 3 ms, p99 7 ms. Request trúng isolate mới tốn 16–21 ms nhưng không bị chặn. Cron từ vựng (`wrangler tail`, 2026-11-24 và 26): lần chạy `empty` p50 9 ms, lớn nhất 17 ms (13 lần, 4 lần vượt 10 ms); lần chạy `sent` 9 và 17 ms (2 lần). `POST /vocab/words` (route đã gỡ, số đo giữ để tham khảo; lô 1 đến 25 từ) p50 7 ms, lớn nhất 28 ms (6 request, 3 vượt 10 ms; phần vượt đến từ isolate lạnh, không từ cỡ lô). `POST /packs/{slug}/import` (`wrangler tail` trên live, 2026-12-12): file 20 mục 1–15 ms (4 request: dry run, nhập, nhập lại, nhập bản sửa), dry run 2.000 mục (925 KB) 17 ms, request đầu sau deploy (isolate lạnh, file 2 mục bị từ chối) 39 ms; các route `/packs` khác 2–25 ms. Mọi lần đều `ok`, không có `exceededCpu`. Thời gian chờ Supabase không tính. |
| Worker, dung lượng | 64 MiB chưa nén (không còn hạn mức sau nén) | 656.64 KiB chưa nén, 216.96 KiB sau gzip (bản Giai đoạn 1; bản Giai đoạn 0 là 563.08 KiB và 191.37 KiB). |
| Supabase Realtime, message | 2 triệu mỗi tháng | Khoảng 6.000 mỗi tháng |
| Supabase Realtime, kết nối | 200 đồng thời | 2 đến 3 |
| Worker, Cron Trigger | 5 mỗi tài khoản | 1 (`*/5 * * * *`, 288 lần chạy mỗi ngày, mỗi lần một RPC) |
| Supabase, project | Tạm dừng sau khoảng một tuần ít hoạt động | Cron từ vựng gọi Supabase 5 phút một lần, giữ project hoạt động |

Chu kỳ poll dự phòng phải đủ thưa để hai máy không tiêu đáng kể hạn mức request; vài phút một lần là dư.

## 9. Rủi ro kỹ thuật

| Rủi ro | Ảnh hưởng | Phương án |
|---|---|---|
| App Groups không dùng được với tài khoản miễn phí | Widget không đọc được dữ liệu | Ngày đầu thử nghiệm A đã dùng được; nếu hỏng về sau, widget lấy ảnh chụp qua localhost. |
| Profile ký hết hạn sau khoảng 7 ngày | Phải build lại định kỳ | Không xảy ra với dạng app này. Kiểm ngày 8 của thử nghiệm A (2026-11-30): WidgetProbe cài 2026-11-22 vẫn mở được, widget vẫn đọc App Group, và app không có `embedded.provisionprofile` nên không có ngày hết hạn profile. Nhánh "A đạt": ký Personal Team, cài theo [hướng dẫn](setup-guide.md#1-cài-app-trên-một-mac), **không build lại định kỳ** và không có script build lại. Kiểm lại OSWidget ở ngày 8 của bản cài (2026-12-05) trong tuần theo dõi. Tài khoản trả phí để sau, khi đó chỉ đổi `DEVELOPMENT_TEAM` trong `apps/macos/project.yml`. |
| Widget làm mới chậm hoặc bị giới hạn | Widget hiện nội dung cũ | Popup là bề mặt tức thì; nếu quá chậm, thay widget bằng cửa sổ SwiftUI ở tầng desktop. Đã đo ngày 2026-11-24: trễ từ `sync.applied` tới `widget.timeline` 33–251 ms (5 lần nghiệm thu), từ yêu cầu reload tới timeline p50 39 ms, lớn nhất 122 ms (45 yêu cầu); khoảng cách nhỏ nhất giữa hai yêu cầu 5006 ms. Số reload trong 24 giờ đầu (15:28:48 ngày 24/11 tới cùng giờ ngày 25/11) là 45, trên ngưỡng 40 của chủ dự án, nhưng cả 45 thuộc lúc nghiệm thu. Đếm lại 12 giờ dùng thật ngày 2026-11-27 (08:56:41 tới 20:56:41, thẻ vocab mỗi giờ, ngưỡng 20 của chủ dự án): 12 yêu cầu (10 do thẻ mới, 2 do một thao tác đã đọc), khoảng cách nhỏ nhất 5290 ms, 100% có timeline trong 5 s (lớn nhất 178 ms): đạt; không thấy hệ thống từ chối hay trễ reload. Mỗi thao tác đã đọc hay xoá gây khoảng 2 reload. Máy ngủ không gây reload thừa; đêm 26–27/11 (thẻ mỗi 5 phút) app sync ở các lần thức tối và gộp 130 thẻ thành 43 reload, và sau khi thức vòng sync đầu áp thẻ mới với đúng một reload. Ngân sách tối đa khi app ở nền vẫn chưa bị chạm tới. |
| Popup cướp focus | Gián đoạn khi đang gõ | Dùng panel không kích hoạt thay cho popover; thử nghiệm C ngày đầu xác nhận panel này không lấy focus khỏi app đang gõ. |
| Worker Rust vượt 10 ms CPU | Request bị Cloudflare chặn ở gói miễn phí | Đã đo ở giai đoạn 0: trượt ngưỡng p99 ≤ 5 ms đặt ra (`POST /items` 11 ms, `GET /events` 7 ms); chủ dự án vẫn giữ Rust và chấp nhận rủi ro. Khi đã ấm, p50 chỉ 2–3 ms; đuôi p99 đến từ request trúng isolate mới đang khởi động Wasm, và các request đó tốn 16–21 ms, vượt hạn mức 10 ms nhưng lần đo không request nào bị chặn. `GET /events?since=0` với 159 sự kiện tốn 15–19 ms, nên Giai đoạn 1 thêm giới hạn số sự kiện mỗi trang. Nếu Cloudflare bắt đầu chặn: viết lại Worker bằng TypeScript, giữ nguyên API và schema. |
| Supabase tạm dừng project | Mất đồng bộ cho tới khi bật lại | Cron giữ hoạt động; app báo rõ khi server không phản hồi. |

## 10. Mở rộng sang nền tảng khác

- **iPhone.** Dùng lại Swift package dùng chung và widget. App iPhone không chạy nền liên tục, nên cần thêm một đường push của Apple ở phía server; đây là phần mới duy nhất về giao thức.
- **Windows.** Client viết riêng (C# với WinUI 3, hoặc Tauri) dùng cùng API. Widget Windows 11 cần một widget provider chuyển envelope thành Adaptive Cards. Kiểu envelope bằng Rust có thể dùng lại nếu client viết bằng Rust.
