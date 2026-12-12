# Định dạng file nhập bộ từ

Tài liệu này mô tả file mà chủ bộ từ dùng để nhập các mục đã dịch sẵn (từ, cụm từ, thành ngữ, kết hợp từ) vào một bộ từ (language pack). Một file chứa một chiều dịch: một ngôn ngữ nguồn và một ngôn ngữ đích. Muốn thêm ngôn ngữ đích thứ hai thì làm file thứ hai.

File có hai dạng tương đương: JSON (`.json`) và Excel (`.xlsx`). File Excel được đổi sang đúng dạng JSON rồi mới kiểm tra, nên mọi quy tắc dưới đây áp dụng cho cả hai.

- JSON Schema cho trình soạn thảo: [`schemas/pack-import.schema.json`](schemas/pack-import.schema.json) (draft 2020-12).
- Ví dụ hợp lệ và không hợp lệ dùng chung cho mọi bộ kiểm tra: [`crates/envelope/tests/fixtures/pack-import/`](../crates/envelope/tests/fixtures/pack-import/README.md).
- Cách tạo gói, lấy mẫu, thử và nhập bằng `os-widget pack`: [hướng dẫn cài đặt §7](setup-guide.md#7-nhập-gói-từ-file); nơi file đi qua Worker và SQL: [architecture §4.4](architecture.md#44-bộ-từ-vựng).

Nhập là "tất cả hoặc không có gì": chỉ cần một mục sai là cả file bị từ chối, và báo lỗi nêu mọi mục sai. Mục có trong bộ từ nhưng không có trong file thì được giữ nguyên.

## 1. Dạng JSON

File JSON mã hoá UTF-8:

```json
{
  "$schema": "https://…/pack-import.schema.json",
  "format": "os-widget/pack-import@1",
  "pack": "english",
  "source_lang": "en",
  "target_lang": "vi",
  "origin": "Oxford Collocations, chapter 3",
  "items": [
    {
      "text": "break the ice",
      "kind": "idiom",
      "ipa": null,
      "pos": null,
      "audio_url": null,
      "context": "He told a joke to break the ice.",
      "synonyms": [],
      "antonyms": [],
      "meanings": [
        { "definition": "to make people feel more relaxed", "examples": ["A game will break the ice."] }
      ],
      "translation": {
        "gloss": "phá vỡ sự ngại ngùng",
        "meanings": [
          { "definition": "làm mọi người bớt ngại ngùng", "examples": ["Một trò chơi sẽ phá vỡ sự ngại ngùng."] }
        ]
      }
    }
  ]
}
```

## 2. Quy tắc

Mỗi vi phạm thành một lỗi nêu đúng đường dẫn của trường, ví dụ `items[3].translation.meanings[0].examples`. Cột cuối cho biết ai kiểm: JSON Schema bắt được trong trình soạn thảo; những quy tắc ghi "server" thì chỉ server kiểm được (cần biết bộ từ, hoặc so nhiều trường hay nhiều mục với nhau).

| Trường | Quy tắc | Ai kiểm |
|---|---|---|
| `format` | đúng chuỗi `os-widget/pack-import@1` | schema |
| `pack` | slug của một bộ từ đã có (`^[a-z0-9][a-z0-9-]{0,62}$`) | schema (dạng), server (tồn tại) |
| `source_lang` | mã 2 hoặc 3 chữ thường, bằng `source_lang` của bộ từ | schema (dạng), server (khớp) |
| `target_lang` | mã 2 hoặc 3 chữ thường, là một trong `target_langs` của bộ từ | schema (dạng), server (khớp) |
| `origin` | 1 đến 200 ký tự, không chỉ có khoảng trắng (tên sách, khoá học hoặc danh sách) | schema |
| `items` | 1 đến 2.000 mục; ở cấp ngoài cùng không có khoá nào khác ngoài `$schema` | schema |
| `text` | không rỗng, một dòng, tối đa 200 ký tự; `lower(btrim(text))` không trùng trong file; được lưu thành `entry.word` | schema, server (trùng) |
| `kind` | `word`, `phrase`, `idiom` hoặc `collocation` | schema |
| `ipa`, `pos` | bắt buộc, không rỗng khi `kind` là `word`; tuỳ chọn với loại khác (cụm động từ có thể ghi `pos`); khi có thì không rỗng | schema |
| `audio_url` | tuỳ chọn, bắt đầu bằng `https://` | schema |
| `context`, `synonyms`, `antonyms` | tuỳ chọn; phần tử của danh sách không rỗng | schema |
| `meanings` | ít nhất một nghĩa; `definition` không rỗng; `examples` là các chuỗi không rỗng | schema |
| `translation` | bắt buộc; `gloss` không rỗng, một dòng; `meanings` có đúng bằng số nghĩa của `meanings`, mỗi nghĩa có `definition` không rỗng và đúng bằng số `examples` của nghĩa gốc cùng vị trí | schema, server (đếm) |
| khoá lạ | bị từ chối ở mọi cấp, để gõ nhầm tên trường không bị bỏ qua âm thầm | schema |

Trường tuỳ chọn có thể bỏ hẳn hoặc ghi `null` (riêng `synonyms`, `antonyms`, `examples` thì bỏ hoặc ghi `[]`). Bản dịch được lưu với `provider` để trống, vì người làm file tự dịch.

## 3. Dạng Excel

File `.xlsx` có hai sheet và ánh xạ sang đúng JSON ở trên.

Sheet `pack`: cột A là khoá, cột B là giá trị, mỗi khoá một dòng.

| A | B |
|---|---|
| `format` | `os-widget/pack-import@1` |
| `pack` | `english` |
| `source_lang` | `en` |
| `target_lang` | `vi` |
| `origin` | `Oxford Collocations, chapter 3` |

Sheet `items`: dòng đầu là tiêu đề, có đúng các cột sau theo thứ tự:

| Cột | Ánh xạ sang JSON |
|---|---|
| `text` | `items[i].text` |
| `kind` | `items[i].kind` |
| `ipa` | `items[i].ipa` |
| `pos` | `items[i].pos` |
| `audio_url` | `items[i].audio_url` |
| `context` | `items[i].context` |
| `synonyms` | `items[i].synonyms` |
| `antonyms` | `items[i].antonyms` |
| `gloss` | `items[i].translation.gloss` |
| `definition` | `items[i].meanings[j].definition` |
| `examples` | `items[i].meanings[j].examples` |
| `definition_translated` | `items[i].translation.meanings[j].definition` |
| `examples_translated` | `items[i].translation.meanings[j].examples` |

- Mỗi dòng là một nghĩa. Dòng có `text` mở một mục mới. Dòng để trống `text` thêm một nghĩa vào mục ở trên, và phải để trống các cột cấp mục (từ `text` đến `gloss`).
- Ô chứa nhiều giá trị (`synonyms`, `antonyms`, `examples`, `examples_translated`) ghi mỗi giá trị một dòng trong ô (Alt+Enter, trên Mac là Option+Enter). Hai cột `examples` và `examples_translated` của cùng một dòng phải có cùng số dòng.
- Ô trống nghĩa là không có giá trị. Dòng trống hoàn toàn được bỏ qua.
- Mọi ô là văn bản. Ô chứa số hoặc ngày là lỗi (định dạng ô là Text trước khi gõ).
- Lỗi của file Excel được báo theo ô, dạng `items!R<dòng> (<cột>)`, bằng cách đổi đường dẫn JSON về ô tương ứng. Ví dụ lỗi `items[0].translation.meanings[1].definition` của một mục bắt đầu ở dòng 5 thành `items!R6 (definition_translated)`. Lỗi ở phần đầu file chỉ vào dòng của khoá trong sheet `pack`, ví dụ `pack!R3 (source_lang)`.

## 4. Ví dụ đủ ba loại

Ba mục dưới đây (một từ, một thành ngữ, một kết hợp từ) nằm chung một file; bản đầy đủ ở [`valid/mixed.json`](../crates/envelope/tests/fixtures/pack-import/valid/mixed.json).

### 4.1 Từ (`word`)

Từ bắt buộc có `ipa` và `pos`. Mục này có hai nghĩa, nghĩa thứ hai không có ví dụ, nên nghĩa dịch thứ hai cũng không có ví dụ.

```json
{
  "text": "serendipity",
  "kind": "word",
  "ipa": "/ˌser.ənˈdɪp.ə.ti/",
  "pos": "noun",
  "audio_url": "https://example.com/audio/serendipity.mp3",
  "context": "Their meeting was pure serendipity.",
  "synonyms": ["chance", "fluke"],
  "antonyms": ["misfortune"],
  "meanings": [
    { "definition": "the luck of finding good things by chance", "examples": ["It was serendipity that we met."] },
    { "definition": "an instance of such luck", "examples": [] }
  ],
  "translation": {
    "gloss": "sự tình cờ may mắn",
    "meanings": [
      { "definition": "sự may mắn tìm thấy điều tốt một cách tình cờ", "examples": ["Chúng tôi gặp nhau thật tình cờ may mắn."] },
      { "definition": "một lần may mắn như thế", "examples": [] }
    ]
  }
}
```

### 4.2 Thành ngữ (`idiom`)

Không cần `ipa` và `pos`; ghi `null` hoặc bỏ hẳn đều được.

```json
{
  "text": "break the ice",
  "kind": "idiom",
  "context": "He told a joke to break the ice.",
  "meanings": [
    { "definition": "to make people feel more relaxed", "examples": ["A game will break the ice."] }
  ],
  "translation": {
    "gloss": "phá vỡ sự ngại ngùng",
    "meanings": [
      { "definition": "làm mọi người bớt ngại ngùng", "examples": ["Một trò chơi sẽ phá vỡ sự ngại ngùng."] }
    ]
  }
}
```

### 4.3 Kết hợp từ (`collocation`)

Một nghĩa có hai ví dụ, nên nghĩa dịch cũng có đúng hai ví dụ.

```json
{
  "text": "heavy rain",
  "kind": "collocation",
  "meanings": [
    { "definition": "rain that falls in large amounts", "examples": ["Heavy rain caused flooding.", "We drove through heavy rain."] }
  ],
  "translation": {
    "gloss": "mưa to",
    "meanings": [
      { "definition": "mưa rơi với lượng lớn", "examples": ["Mưa to gây ngập lụt.", "Chúng tôi lái xe qua cơn mưa to."] }
    ]
  }
}
```

### 4.4 Ba mục đó trong sheet `items`

Ô nhiều dòng được ghi bằng `⏎`. Cột `audio_url` và `context` của dòng 2 được rút gọn cho dễ đọc.

| Dòng | text | kind | ipa | pos | audio_url | context | synonyms | antonyms | gloss | definition | examples | definition_translated | examples_translated |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2 | serendipity | word | /ˌser.ənˈdɪp.ə.ti/ | noun | https://…/serendipity.mp3 | Their meeting was… | chance⏎fluke | misfortune | sự tình cờ may mắn | the luck of finding good things by chance | It was serendipity that we met. | sự may mắn tìm thấy điều tốt một cách tình cờ | Chúng tôi gặp nhau thật tình cờ may mắn. |
| 3 | | | | | | | | | | an instance of such luck | | một lần may mắn như thế | |
| 4 | break the ice | idiom | | | | He told a joke to break the ice. | | | phá vỡ sự ngại ngùng | to make people feel more relaxed | A game will break the ice. | làm mọi người bớt ngại ngùng | Một trò chơi sẽ phá vỡ sự ngại ngùng. |
| 5 | heavy rain | collocation | | | | | | | mưa to | rain that falls in large amounts | Heavy rain caused flooding.⏎We drove through heavy rain. | mưa rơi với lượng lớn | Mưa to gây ngập lụt.⏎Chúng tôi lái xe qua cơn mưa to. |
