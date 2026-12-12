# Kiến trúc: os-widget

Cập nhật: 2026-11-30. Trạng thái: server (mục 3, 4.1 đến 4.3, 5 phía server) đã chạy trên bản deploy và qua nghiệm thu Giai đoạn 1, xem [roadmap.md](roadmap.md#giai-đoạn-1-server); app thanh menu và widget (mục 6) đã cài và qua nghiệm thu Giai đoạn 2 và 3; bộ từ vựng (mục 4.4, thẻ `vocab` và phát âm ở mục 6) đã chạy trên bản deploy và qua nghiệm thu Giai đoạn 4, xem [roadmap.md](roadmap.md#giai-đoạn-4-từ-vựng). Giai đoạn 0 có kết quả đo ở [roadmap.md](roadmap.md#giai-đoạn-0-kiểm-chứng). Các điểm còn ghi "chưa kiểm chứng" vẫn chờ giai đoạn 0 hoặc giai đoạn dùng tới chúng. Giao diện đã làm lại và đổi tên hiển thị thành "What's up" (mục 6, "Giao diện What's up"). Yêu cầu nằm ở [prd.md](prd.md).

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
    DB[(Supabase Postgres<br/>items + events)]
    RT[Supabase Realtime]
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
  APP --> POP
  APP --> SH --> WID
```

Ngoại lệ với việc server là nơi duy nhất giữ dữ liệu là nhắc nhở cục bộ: người dùng tạo chúng trên một Mac, chúng chỉ bắn và chỉ có dòng trên máy đó, không bao giờ lên server (mục 6, "Nhắc nhở cục bộ").

Hai nguyên tắc xuyên suốt:

- **Nội dung chỉ đi qua Worker.** Supabase Realtime chỉ báo "có gì mới", không mang nội dung.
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

| Endpoint | Token | Vai trò |
|---|---|---|
| `POST /items` | publish | Validate envelope, lưu mục. Trả về `{"id": "..."}`: 201 khi tạo mục mới; 200 với `id` của mục đã có khi cùng `dedupe_key` đã được lưu (kể cả khi mục đó đã bị xoá, hoặc đã hết hạn nhưng chưa bị job dọn dẹp hằng ngày lúc 03:17 UTC xoá hẳn), và không sinh sự kiện mới. Vì vậy một khoá cố định đi với `ttl` ngắn có thể nhận 200 mà không có mục nào hiện ra cho tới lần dọn tiếp theo. |
| `GET /items` | client | `{"seq": <n>, "items": [...]}`: các mục chưa xoá và chưa hết hạn, mới nhất trước, cùng `seq` mới nhất đọc trước danh sách. Dùng cho lần đồng bộ đầu và để đối chiếu định kỳ. |
| `GET /events?since=<seq>&limit=<n>` | client | Các sự kiện có `seq` lớn hơn `since`, theo thứ tự tăng dần. `since` bắt buộc, số nguyên ≥ 0. `limit` mặc định 100, giá trị lớn hơn bị hạ về 100, giá trị nhỏ hơn 1 hoặc không phải số nguyên trả 400. Client gọi tiếp với `seq` cuối cùng khi nhận đủ một trang. Sự kiện `item.created` kèm toàn bộ mục trong trường `item`. |
| `PATCH /items/{id}` | client | Body `{"read": true}` hoặc `{"read": false}`; body khác trả 400. 204 khi mục ở đúng trạng thái yêu cầu (gửi lại không sinh sự kiện mới); 404 khi mục không tồn tại hoặc đã bị xoá. |
| `DELETE /items/{id}` | client | Xoá mềm. 204 khi mục tồn tại, dù vừa xoá hay đã xoá trước đó (xoá lại không sinh sự kiện); 404 khi không có mục đó. |
| `GET /packs` | publish | Mọi gói kèm chiều dịch, trạng thái và số mục (hàm SQL `pack_list`). |
| `POST /packs` | publish | Tạo một gói nháp. Body `{"slug", "name", "source_lang", "target_langs", "sources"}` (`target_langs` và `sources` tuỳ chọn, khoá lạ bị từ chối). 201 với gói; 409 khi slug đã có; 400 `{"error": "invalid pack", "message": …}` khi giá trị sai. |
| `GET /packs/{slug}` | publish | Gói kèm số mục và số bản dịch theo ngôn ngữ (`pack_counts`) và nguồn dữ liệu; 404 khi không có gói đó. |
| `PATCH /packs/{slug}` | publish | Đổi `name`, `target_langs`, `status` (`draft` hoặc `published`) hoặc `sources`. 200 với gói; 404 khi không có gói; 400 khi khoá hoặc giá trị sai. |
| `POST /packs/{slug}/import?dry_run=true\|false` | publish | Chuyển nguyên file nhập ([định dạng](pack-import-format.md)) sang hàm SQL `pack_import`, không parse trong Worker. `dry_run` bắt buộc, để một lệnh gõ thiếu không ghi thật. 200 `{"added", "updated", "unchanged", "other_langs_reset", "dry_run"}`; 422 `{"errors": [{"path", "message"}, …]}` với mọi lỗi của file (tối đa 200, phần còn lại đếm ở `more`) và không ghi gì; 404 `{"error": "pack not found"}` khi slug lạ; 413 khi body quá 5 MB; 400 khi body không phải JSON hoặc thiếu `dry_run`. |

Token đặt trong header `Authorization: Bearer`. Có hai token tách riêng, lưu dưới dạng secret `PUBLISH_TOKEN` và `CLIENT_TOKEN` của Worker: token publish chỉ gọi được `POST /items` và các route `/packs`, token client gọi được mọi endpoint còn lại. Thiếu header hoặc token không khớp token nào trả 401; đúng một token nhưng sai loại cho endpoint trả 403. Token được kiểm trước khi định tuyến, nên người không có token không dò được đường dẫn nào tồn tại. Lộ token publish không cho phép đọc nội dung.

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
  dedupe_key  text unique,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz,
  read_at     timestamptz,
  deleted_at  timestamptz
);

create table events (
  seq        bigint generated always as identity primary key,
  type       text not null,        -- item.created | item.read | item.unread | item.deleted
  item_id    text not null,
  created_at timestamptz not null default now()
);
```

- Một trigger trên `items` ghi một dòng vào `events` cho mỗi lần thêm, đổi `read_at` hoặc đặt `deleted_at`. Sự kiện và dữ liệu nằm trong cùng transaction, nên nhật ký không lệch khỏi dữ liệu.
- Xoá là xoá mềm (`deleted_at`). Client tự ẩn mục hết hạn theo `expires_at`, nên hết hạn không cần sự kiện.
- Hàm `purge_old_rows()` chạy mỗi ngày lúc 03:17 UTC bằng `pg_cron` ngay trong Supabase, không tốn CPU của Worker và không dùng Cron Trigger. Hàm xoá hẳn mục đã hết hạn, mục đã xoá mềm quá 30 ngày và sự kiện cũ hơn 30 ngày. Thời gian giữ 30 ngày bằng nhau cho mục đã xoá và sự kiện, nên client bắt kịp trong vòng 30 ngày vẫn thấy `item.deleted` trước khi mục biến mất; thời gian giữ độc lập với `ttl`. Không role nào ngoài chủ hàm và tác vụ cron được gọi hàm này, nên khoá anon không gọi được `rpc/purge_old_rows`.
- `item.created` của một mục đã bị dọn hẳn vẫn còn trong nhật ký tới khi chính sự kiện đó bị dọn; khi đó `GET /events` trả `"item": null` và client bỏ qua sự kiện.
- Bảng `events` nằm trong publication của Supabase Realtime. Bảng này chỉ chứa `seq`, `type`, `item_id`, không chứa nội dung, nên khoá anon nhúng trong app chỉ được đọc riêng bảng này. Quyền đóng ở hai lớp: quyền bảng (bỏ mọi quyền mặc định của `anon` và `authenticated`, chỉ cấp lại `select` trên `events` cho `anon`) và RLS (một chính sách cho `anon` đọc `events`). Một chính sách thiếu hay sai vì vậy không tự làm lộ dữ liệu. Bảng `items` không cấp quyền nào cho khoá anon; chỉ khoá service role của Worker đọc và ghi bảng này. Project đã tắt khoá anon kiểu JWT cũ; app dùng khoá publishable (`sb_publishable_...`).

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
  sent_at        timestamptz,              -- chỉ bộ gửi chung hiện tại dùng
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

Schema nằm ở `supabase/migrations/20261124000000_vocab.sql` (`settings`, bản đầu của hai hàm) và `supabase/migrations/20261203000000_language_packs.sql` (ba bảng gói) và `supabase/migrations/20261213000000_pack_import.sql` (các hàm quản lý gói, `pack_import`, bản hiện tại của `vocab_tick`, và lệnh xoá hàm SQL nạp lô từ cũ). Migration gói chuyển mọi dòng của bảng cũ `vocab_words` sang gói `english` ("English", nguồn `en`, đích `{vi}`, `published`, nguồn dữ liệu Free Dictionary API), giữ `entry`, `origin`, `added_at`, `sent_at`, rồi xoá `vocab_words`; số từ hoặc số `context` lệch thì cả migration bị huỷ. Mọi bảng không cấp quyền nào cho `anon` và `authenticated` và bật RLS không có chính sách; mọi hàm chỉ `service_role` (Worker) gọi được. Gỡ từng migration mà không khôi phục cả bản dump: `supabase/rollback/20261203000000_language_packs.down.sql` và `supabase/rollback/20261213000000_pack_import.down.sql` (xem [hướng dẫn](setup-guide.md#6-migration-và-sao-lưu)).

**Hợp đồng dữ liệu của gói.** Plan web app nhiều người dùng và plan nhập gói từ file dựa vào bảng này; plan nào cũng thêm migration của riêng mình với mốc thời gian của riêng mình.

| Bảng, cột hoặc hàm | Ai ghi | Ai đọc |
|---|---|---|
| `language_packs` | `pack_create`, `pack_update` (và dòng `english` do migration gói tạo) | bộ gửi, web app |
| `pack_words` (`entry`, `enrich_status`, `enrich_error`, `origin`) | chỉ `pack_import` | bộ gửi, web app |
| `pack_words.sent_at` | chỉ `vocab_tick()` chung hiện tại | plan web app xoá cột này khi gửi theo từng người dùng |
| `pack_word_translations` | chỉ `pack_import` (và trigger trên `pack_words` đưa về `pending`) | bộ gửi (qua `pack_word_body`), web app |
| `pack_word_body(pack_id, word)` | migration gói | bộ gửi hiện tại và bộ gửi của plan web app |
| `pack_counts(pack_id)` | migration gói | trang admin của web app, `GET /packs/{slug}` (`os-widget pack status`) |

Quy tắc: `entry` không bao giờ chứa `translations` (bị bỏ ở mọi lần ghi); `entry` đổi thì các bản dịch của từ đó về `pending` và `reviewed_fields` bỏ mọi đường dẫn không còn trong `entry` mới. Hai quy tắc này do trigger trên `pack_words` giữ, nên đúng với mọi bên ghi, không riêng `pack_import`. Bộ gửi chỉ đọc gói `published`, từ `enrich_status = 'done'` và bản dịch `status = 'done'` có `lang` nằm trong `target_langs` của gói. Chỉ plan nhập gói từ file được thêm cột vào ba bảng gói; plan web app không sửa chúng.

- **`pack_word_body(pack_id, word)`** trả body của mục `vocab`: `entry` bỏ khoá `translations`, cộng `"translations": {"<lang>": {"gloss", "meanings", "provider"}}` dựng từ các dòng bản dịch thoả quy tắc trên (`provider` là `null` thì không có khoá). Không có dòng nào thì không có khoá `translations`, nên body giống hệt `entry` đã lưu. Từ lạ hoặc chưa có `entry` thì trả `null`; hàm không xét `enrich_status`, bộ gửi chỉ hỏi từ `done`.
- **`pack_counts(pack_id)`** trả `{"words": {"pending", "done", "failed", "total"}, "translations": {"<lang>": {"pending", "done", "failed"}}}`, đủ mọi trạng thái kể cả số 0; `translations` gồm các ngôn ngữ đích của gói và mọi ngôn ngữ khác đã có dòng. Gói lạ thì trả `null`. Đây là nguồn duy nhất của các số này cho trang admin và lệnh `pack status`.
- **`reviewed_fields`** là các đường dẫn `gloss`, `meanings[N].definition`, `meanings[N].examples[M]` (đếm từ 0), cùng cách đặt tên với lỗi của crate `envelope`.

| Khoá `settings` | Giá trị đã chốt | Ý nghĩa |
|---|---|---|
| `vocab_enabled` | `true` | Tắt thì cron trả `disabled`. |
| `vocab_interval_minutes` | `60` | Chu kỳ gửi, 1 phút đến 10 năm. |
| `vocab_when_exhausted` | `"rotate"` | `"rotate"` (quay vòng) hoặc `"stop"` khi mọi từ đã gửi. |
| `vocab_priority` | `"normal"` | `priority` của mục `vocab`; `normal` làm popup tự mở. |
| `vocab_item_ttl_seconds` | `86400` | `ttl` của mục `vocab` (1 ngày), 1 giây đến 1 năm. |
| `vocab_last_sent_at` | do `vocab_tick` ghi | Thời điểm gửi gần nhất. |

Giá trị sai kiểu hoặc ngoài khoảng không làm hàm lỗi: hàm dùng giá trị mặc định ở bảng trên và ghi tên khoá vào `warnings` của kết quả.

- **Nhập file là cách duy nhất đưa mục vào gói.** Lệnh nạp từ từ sách và từ điển, route nạp lô từ và hàm SQL ghi của route đó đã bị gỡ (migration `20261213000000_pack_import.sql`). Chủ gói tự chuẩn bị nội dung và bản dịch trong một file `.xlsx` hoặc `.json` theo [định dạng file nhập](pack-import-format.md), mỗi file một chiều dịch, rồi chạy `os-widget pack import` ([hướng dẫn](setup-guide.md#7-nhập-gói-từ-file)). Không còn tra từ điển hay dịch máy. CLI chỉ đổi `.xlsx` sang JSON của định dạng và kiểm bố cục sheet; Worker chuyển nguyên file sang `pack_import` mà không đọc nội dung, vì parse 2.000 mục không vừa 10 ms CPU.
- **`pack_import(p_slug, p_file, p_dry_run)`** là bộ kiểm duy nhất của định dạng nhập. Nó kiểm phần đầu file với gói (`source_lang` bằng của gói, `target_lang` là một trong `target_langs`), từng mục và chữ trùng trong file. Có một lỗi là cả file bị từ chối, không ghi gì, và kết quả nêu mọi lỗi kèm đường dẫn JSON (CLI đổi về ô với file Excel). File hợp lệ thì mỗi mục được xếp `added` (chưa có trong gói), `updated` (`entry` hoặc bản dịch của `target_lang` khác bản đã lưu) hoặc `unchanged`; khoá là `lower(btrim(text))`. Mục đổi ghi `entry`, `origin` và `enrich_status` `done` vào `pack_words`, và dòng bản dịch của `target_lang` với `status` `done`, `provider` rỗng. Mục có trong gói nhưng không có trong file được giữ nguyên; nhập không xoá mục. Khi `entry` của một mục đổi, trigger ở trên đưa bản dịch các ngôn ngữ khác của mục đó về `pending`; số đó là `other_langs_reset` và CLI in một dòng `warning:`. Vì vậy file cho ngôn ngữ đích thứ hai phải lặp lại y nguyên phần nguồn của từng mục. Các lần nhập thật vào cùng một gói chạy lần lượt (khoá advisory). `dry_run` kiểm và đếm như thật nhưng không ghi.
- **Gửi theo chu kỳ bằng Cron Trigger của Worker** `*/5 * * * *` (một trigger, khai báo trong `crates/worker/wrangler.toml`). Mỗi lần chạy, Worker chỉ gọi `POST /rest/v1/rpc/vocab_tick` và ghi một dòng log `vocab.tick status=<status>` (không ghi từ). Mọi logic nằm trong hàm SQL `vocab_tick()`, chạy trong một transaction:
  1. Lấy khoá advisory, nên hai lần chạy chồng nhau không gửi trùng.
  2. Đọc các khoá `vocab_*` của `settings`. `vocab_enabled` là `false` thì trả `disabled`.
  3. Chưa tới hạn thì trả `not_due`. Tới hạn khi `now() >= vocab_last_sent_at + vocab_interval_minutes - 1 phút`; phút trừ đi bù cho độ lệch giữa các lần chạy cron.
  4. Chọn ngẫu nhiên một từ chưa gửi (`sent_at` rỗng) trong các từ `enrich_status` `done` của gói `published`; gói nháp và từ chưa làm giàu không bao giờ được gửi. Không còn từ nào: không có từ gửi được thì trả `empty`; `vocab_when_exhausted` là `"stop"` thì trả `exhausted`; `"rotate"` thì xoá `sent_at` của mọi từ trong gói `published` rồi chọn lại, trừ từ vừa gửi gần nhất (khi có hơn một từ). Có nhiều gói `published` thì một từ là cặp (gói, từ), nên cùng một từ ở gói khác vẫn được chọn.
  5. Tạo một mục `items`: `kind` `vocab`, `source` `vocab-cron`, `priority` theo `vocab_priority`, `title` là từ, `summary` là `(<pos>) ` cộng 140 ký tự đầu của nghĩa đầu, `body` là `pack_word_body(pack_id, word)`, `dedupe_key` `vocab:<word>:<phút UTC>`, `expires_at` theo `vocab_item_ttl_seconds`. Trigger có sẵn trên `items` ghi `item.created`, nên client nhận mục `vocab` như mọi mục khác. Khoá `dedupe_key` đã có thì trả `duplicate`.
  6. Ghi `sent_at` của từ và `vocab_last_sent_at`, trả `sent` kèm `word`, `item_id`, `rotated`.

  Đổi chu kỳ, mức ưu tiên hay cách xử lý khi hết từ vì vậy là sửa một dòng `settings`, có hiệu lực ở lần chạy cron kế tiếp, không phải deploy lại. Đã kiểm trên live: chu kỳ 5 phút cho các thẻ cách nhau 300–301 giây, 15 phút cho 899 giây; bộ 62 từ quay vòng hai lần trong một đêm, không gửi lại ngay từ vừa gửi và không có mục rỗng ([nghiệm thu server](../plans/261124-1415-m4-vocab/reports/acceptance-server.md)).

Hạn mức Cron Trigger ở gói miễn phí: tối đa 5 Cron Trigger mỗi tài khoản, 10 ms CPU mỗi lần chạy, nhịp nhỏ nhất 1 phút. Cron của bộ từ chỉ dùng một trigger. CPU đo được ở mục 8: một số lần chạy vượt 10 ms (isolate lạnh) mà vẫn `ok`. Nếu Cloudflare bắt đầu chặn lần chạy cron vì CPU, cùng hàm `vocab_tick()` được lên lịch bằng `pg_cron` (như `purge_old_rows`) và gỡ Cron Trigger, không phải sửa mã Worker.

## 5. Giao thức đồng bộ

```mermaid
sequenceDiagram
  participant P as Bên gửi
  participant W as Worker
  participant DB as Supabase
  participant C as App
  P->>W: POST /items
  W->>DB: insert items (trigger ghi events)
  DB-->>C: Realtime: có dòng events mới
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
- **Cấu hình.** URL Worker, URL Supabase và khoá publishable lưu trong `UserDefaults` của app; token client lưu trong Keychain (service `local.oswidget.app`). Nhập ở cửa sổ "Cài đặt…".
- **Kho cục bộ.** Một file `store.json` trong group container `22LZWPB3XL.os-widget` (`StoreLocation.appGroup`), ghi lại sau mỗi thay đổi: mục, cursor, hàng đợi thao tác, cài đặt popup, lần đối chiếu cuối. Tên file riêng nên không đụng dữ liệu của app thử nghiệm A dùng chung container. Chỉ app ghi `store.json`; widget không ghi kho mà để thao tác vào hộp thư riêng (xem "Widget đã làm (Giai đoạn 3)" bên dưới), nên không cần phối hợp ghi giữa hai tiến trình. Vị trí này theo nhánh "A đạt", đã được kiểm ngày 8 (2026-11-30, xem §9).
- **Realtime.** Client kênh Phoenix tự viết trên `URLSessionWebSocketTask` (không dùng `supabase-swift`), join `postgres_changes` `INSERT` trên `events` bằng khoá publishable. Tín hiệu chỉ kích hoạt một vòng sync, không mang dữ liệu. Heartbeat 25 giây; mất kết nối thì nối lại với thời gian chờ tăng dần từ 1 giây tới tối đa 60 giây.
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

### Chia sẻ dữ liệu giữa app và widget

Phương án chính là App Group với định danh có tiền tố Team ID, dạng mà Apple mô tả là không cần đăng ký trên trang Developer. Thử nghiệm A ngày đầu cho thấy App Group dạng `<TeamID>.os-widget` dùng được giữa app và widget khi ký bằng Personal Team miễn phí, và Xcode không nhúng provisioning profile nào. Lần kiểm ngày 8 (2026-11-30) cho thấy app còn chạy và widget còn đọc App Group sau 8 ngày ([roadmap.md](roadmap.md#giai-đoạn-0-kiểm-chứng)). Nếu không được, widget lấy ảnh chụp từ app qua HTTP trên localhost.

## 7. Bảo mật

| Tài sản | Bảo vệ |
|---|---|
| Nội dung các mục | Chỉ đọc được qua Worker với token client. |
| Quyền publish | Token publish riêng; lộ token này không lộ nội dung. |
| Khoá service role của Supabase | Chỉ nằm trong secret của Worker. |
| Khoá anon của Supabase trong app | Chỉ đọc được bảng `events` (số thứ tự và id). |
| Token client trên máy | Lưu trong Keychain. |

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
