# Bên gửi Hermes và bộ sinh từ vựng

Phase 9, bước đọc và đề xuất. Session `m5-p09-cook`, 2026-11-27 23:25 (Asia/Saigon). Chưa sửa gì trong `~/.hermes`; mọi bước dưới mục "Đề xuất" là bước **[operator]**, chờ duyệt.

## Kết luận

- Hermes không có hook nào chạy sau một cron job. Gateway hooks không nạp cho cron, plugin hooks và outbound webhooks không có sự kiện "cron job xong" (chỉ `on_session_end`, không mang id job).
- Điểm nối chọn: thêm **một cron job `no_agent` của chính Hermes** chạy một script trong `~/.hermes/scripts/`. Script đọc file kết quả mỗi lần chạy của job đã chọn (`cron/output/<job_id>/<thời điểm>.md`) và gọi `os-widget publish` một lần cho mỗi lần chạy. Không sửa job hiện có, không sửa mã Hermes.
- Hermes hiện chỉ có hai cron job; một đang tạm dừng. Đề xuất nối `content-studio-source-digest` (hằng tuần, đang chạy).
- `vocab_tick` đang gửi đúng cấu hình: từ 08:56 sáng nay, mỗi giờ một thẻ (trừ lần chạy lại tiêu chí 4 của M4); thẻ gần nhất lúc 22:40:32.

## Hermes đọc được gì (chỉ đọc)

Nguồn: `~/.hermes/hermes-agent/cron/AGENTS.md`, `website/docs/user-guide/features/cron.md` và `hooks.md`, `cron/scheduler_script.py`, `cron/scheduler_prompt.py`, `hermes_cli/plugins.py`. Không đọc `~/.hermes/.env`, `auth.json`, `mcp-tokens/` hay file secret nào.

- Gateway Hermes đang chạy trên MacBook (`gateway.pid` từ 2026-11-22 16:35) và giữ ticker cron cho mọi profile (`default` và `lead`, …).
- Mỗi lần chạy ghi `cron/output/<job_id>/<YYYY-MM-DD_HH-MM-SS>.md` dưới home của profile sở hữu job. File có tiêu đề `# Cron Job: <tên>`, `## Prompt`, rồi `## Response` (câu trả lời cuối của agent) hoặc `## Error`.
- Job `no_agent`: script là file trong `HERMES_HOME/scripts/`; stdout rỗng là lượt im lặng; mã thoát khác 0 thì Hermes gửi cảnh báo lỗi tới `deliver`. Script có timeout 3600 s.
- Biến môi trường của script dựng từ môi trường tiến trình gateway qua bộ lọc; biến chứa secret chỉ tới script khi tên nằm trong `terminal.env_passthrough` của `config.yaml` profile sở hữu job. `config.yaml` của profile `default` hiện chưa có khoá `terminal.env_passthrough`.
- Sao lưu kiểu Hermes: bản sao trong `~/.hermes/backups/` tên `<file>.<yymmdd-hhmm>-<lý do>` (ví dụ `lead.config.yaml.261122-0018-lead-cron`).

### Các điểm nối đã xét

| Điểm nối | Kết quả |
|---|---|
| Gateway hooks (`~/.hermes/hooks/`, `HOOK.yaml`) | Loại: tài liệu ghi "cron never load gateway hooks". |
| Plugin hook hoặc outbound webhook | Loại: không có sự kiện cron; `on_session_end` không mang id job hay lần chạy, và POST tới URL cố định với body của Hermes, không phải envelope của os-widget. |
| Trường `script` của job hiện có | Loại: script chạy **trước** agent, không thấy kết quả. |
| Thêm câu "chạy `os-widget publish`" vào prompt của job | Dự phòng 2: phụ thuộc agent làm đúng, khó đặt `dedupe_key` ổn định. |
| Job `no_agent` đọc `cron/output` rồi publish | **Chọn**: chạy trong Hermes, tách khỏi job gốc, mỗi lần chạy một khoá dedupe ổn định. |
| LaunchAgent macOS chạy cùng script | Dự phòng 1, nếu job `no_agent` không nhận được biến môi trường. |

## Cron job hiện có

| Profile | Id | Tên | Lịch | Trạng thái | Làm gì | Gửi tới | Lần chạy gần nhất |
|---|---|---|---|---|---|---|---|
| `lead` | `ee02c2aef187` | `content-studio-source-digest` | `0 9 * * 1` (9:00 thứ Hai) | bật | Lead của content-studio nhận đề bài source-digest (GitHub trending), trả tin cho operator: mục tiêu bài, giọng, câu hỏi, hoặc lý do chờ | Discord kênh `content-studio` | 2026-11-23 09:02, `ok`; lần tới 2026-11-30 09:00 |
| `default` | `61b9ca9871d0` | `dk-discover` | mỗi 20160 phút (14 ngày) | tạm dừng từ 2026-11-12, lý do "chờ đợt chạy thử" | Chạy bước discover của skill design-kit, gửi digest và bài forum | Discord | chưa chạy theo lịch |

Profile `author`, `author-research`, `dk-verifier`, `editor` không có cron job.

**Đề xuất:** nối `content-studio-source-digest`. Đây là job duy nhất đang chạy, mỗi tuần một lần nên không gây nhiều popup, và kết quả của nó là tin chờ operator trả lời, đúng loại cần báo trên máy. `dk-discover` để sẵn một dòng trong script, bật khi operator cho job đó chạy lại.

## Đề xuất (chờ operator duyệt)

### 1. CLI

CLI chưa cài (`which os-widget` không thấy, `~/.cargo/bin` không có). Cài từ repo này:

```bash
cargo install --path /Users/onedayin20902/personal/os-widget/crates/cli --locked
# -> ~/.cargo/bin/os-widget
```

Script gọi đường dẫn tuyệt đối `~/.cargo/bin/os-widget`, không phụ thuộc `PATH` của gateway.

### 2. Hai biến trong `~/.hermes/.env` (chỉ tên)

- `OS_WIDGET_SERVER`: URL Worker.
- `OS_WIDGET_PUBLISH_TOKEN`: token publish (cùng token publish đang có trong Keychain `os-widget-publish-token`, hoặc một token publish mới).

### 3. Cho script thấy hai biến: `~/.hermes/config.yaml`

Thêm dưới khối `terminal:` hiện có:

```yaml
  env_passthrough: [OS_WIDGET_SERVER, OS_WIDGET_PUBLISH_TOKEN]
```

Lưu ý: `env_passthrough` cũng đưa hai biến này vào phiên terminal của agent profile `default`. Token chỉ có quyền publish, nên rủi ro là agent có thể gửi một mục; chấp nhận được theo D39. Nếu operator không muốn vậy: script đọc token từ Keychain (`security find-generic-password -s os-widget-publish-token -w`), không cần `.env`, `env_passthrough` hay khởi động lại, nhưng lệch D39.

### 4. Script `~/.hermes/scripts/os-widget-publish.sh` (mode 700)

```bash
#!/usr/bin/env bash
# Sends one os-widget notification for each finished run of the chosen Hermes
# cron jobs. Runs as a Hermes no_agent cron job; prints nothing when there is
# nothing new, and exits 1 (so Hermes reports it) when a publish fails.
set -uo pipefail

cli="$HOME/.cargo/bin/os-widget"
state="$HOME/.hermes/cron/os-widget-published.txt"
max_age=$((8 * 86400))   # covers the last run of a weekly job
# "<job name>|<output dir of the job>"
jobs=(
  "content-studio-source-digest|$HOME/.hermes/profiles/lead/cron/output/ee02c2aef187"
  # "dk-discover|$HOME/.hermes/cron/output/61b9ca9871d0"
)

touch "$state"
now=$(date +%s)
failed=0
for entry in "${jobs[@]}"; do
  job="${entry%%|*}"
  dir="${entry#*|}"
  [[ -d "$dir" ]] || continue
  for file in "$dir"/*.md; do
    [[ -f "$file" ]] || continue
    age=$((now - $(stat -f %m "$file")))
    ((age >= 60 && age <= max_age)) || continue   # skip a file still being written, and old runs
    run="$(basename "$file" .md)"
    key="hermes:$job:$run"
    grep -qxF "$key" "$state" && continue
    # First non-empty line of the agent's answer, without markdown marks, at most 200 characters.
    summary="$(awk '/^## Response/ {on = 1; next} on && NF {print; exit}' "$file" \
      | perl -CSD -pe 's/[*_`#>]//g; s/^[\s-]+//; $_ = substr($_, 0, 200)')"
    if [[ -z "$summary" ]]; then
      grep -q '^## Error' "$file" && summary="Lần chạy lỗi, xem Hermes." || summary="Chạy xong, không có câu trả lời."
    fi
    if "$cli" publish --source hermes --title "Hermes: $job" --summary "$summary" \
        --dedupe-key "$key" >/dev/null; then
      echo "$key" >>"$state"
    else
      echo "os-widget publish failed for $key"
      failed=1
    fi
  done
done
exit "$failed"
```

Envelope mỗi lần chạy: `kind` `notification`, `source` `hermes`, `title` `Hermes: content-studio-source-digest`, `summary` dòng đầu câu trả lời, `dedupe_key` `hermes:content-studio-source-digest:<YYYY-MM-DD_HH-MM-SS>`, `priority` và `ttl` mặc định của server. Không có `--link`: kênh Discord chỉ có id kênh, không có id server để dựng URL `https://discord.com/channels/<server>/<kênh>` (xem câu hỏi mở).

Chống trùng hai lớp: file trạng thái bỏ qua lần chạy đã gửi; nếu file trạng thái mất, server trả lại mục cũ theo `dedupe_key` và không tạo mục mới.

### 5. Tạo job

```bash
hermes cron create "every 10m" --no-agent --script os-widget-publish.sh \
  --deliver local --name os-widget-publish
```

Profile `default`, `deliver` `local`: lượt không có gì mới thì im lặng; publish lỗi thì cảnh báo ghi vào `~/.hermes/cron/output/<id>/`. Độ trễ tối đa từ lúc job gốc xong tới khi lên widget khoảng 10 phút, không ảnh hưởng PRD §10.1 (đo từ lúc publish tới popup).

### 6. Khởi động lại gateway: cần

Môi trường của script dựng từ môi trường tiến trình gateway, nạp `.env` lúc khởi động; hai biến mới chỉ tới script sau `hermes gateway restart`. Chọn lúc không có job chạy (tránh thứ Hai 9:00).

### 7. Sao lưu trước khi sửa (stamp ví dụ `261128-0900`)

```bash
cp -p ~/.hermes/config.yaml ~/.hermes/backups/config.yaml.261128-0900-os-widget
cp -p ~/.hermes/cron/jobs.json ~/.hermes/backups/cron-jobs.json.261128-0900-os-widget
cp -p ~/.hermes/.env ~/.hermes/backups/.env.261128-0900-os-widget   # giữ mode 600
```

`profiles/lead/cron/jobs.json` không bị sửa.

### 8. Rollback

1. `hermes cron remove <id của os-widget-publish>`.
2. Xoá `~/.hermes/scripts/os-widget-publish.sh` và `~/.hermes/cron/os-widget-published.txt`.
3. Chép lại `config.yaml` và `.env` từ bản sao lưu (hoặc xoá dòng `env_passthrough` và hai biến).
4. `hermes gateway restart`.
5. Tuỳ chọn: `cargo uninstall cli`; xoá mục thử trên os-widget.

### 9. Kiểm sau khi áp (theo yêu cầu 4 và Validation của phase)

1. `grep -c OS_WIDGET_PUBLISH_TOKEN ~/.hermes/.env` là 1 (chỉ đếm).
2. `hermes cron run <id của os-widget-publish>`: lần chạy 2026-11-23 09:02 của `content-studio-source-digest` (trong 8 ngày) được gửi, không cần chạy lại agent hay gửi gì lên Discord. `GET /items` có đúng một mục `source` `hermes`, `dedupe_key` `hermes:content-studio-source-digest:2026-11-23_09-02-27`; ghi `id`.
3. Chạy lại lần nữa: không mục mới. Xoá dòng khoá khỏi file trạng thái rồi chạy lại: server trả cùng `id`.
4. Popup trên MacBook: dòng `popup.shown` của mục đó.
5. Lần chạy thật 2026-11-30 09:00: mục mới trong khoảng 10 phút sau khi job xong.

## `vocab_tick` đang gửi (D40)

Đọc live lúc 2026-11-27 23:23:44, một phiên `default_transaction_read_only` qua session pooler, mật khẩu lấy từ Keychain trong lệnh, không in ra. Không đổi `settings`.

| Khoá `settings` | Giá trị |
|---|---|
| `vocab_enabled` | `true` |
| `vocab_interval_minutes` | `60` |
| `vocab_priority` | `"normal"` |
| `vocab_when_exhausted` | `"rotate"` |
| `vocab_item_ttl_seconds` | `86400` |
| `vocab_last_sent_at` | `2026-11-27T15:40:32Z` (22:40:32) |

- `vocab_words`: 62 từ.
- Mục `source` `vocab-cron` trong 24 giờ: **132**, từ 23:25 hôm qua tới **22:40:32** (mục gần nhất); không mục nào bị xoá, một mục đã đọc. Tổng từ đầu: 148, mục đầu 2026-11-26 22:05:32.
- Theo giờ: 23:25 hôm qua tới 08:55 cách 5 phút (115 mục) là lần chạy tiêu chí 4 của M4 bị máy ngủ kéo dài, đã trả về 60 lúc 08:56:41 ([acceptance-server.md](../../261124-1415-m4-vocab/reports/acceptance-server.md) Phần 2). Từ 09:55 tới 20:55 mỗi giờ đúng một mục (12 mục, phút :55). 21:15, 21:20, 21:25 và 21:40 là lần chạy lại tiêu chí 4 (5 rồi 15 phút, Phần 3). Sau khi trả về 60, mục kế tiếp 22:40:32; mục sau đó dự kiến khoảng 23:40.
- Kết luận: với `vocab_interval_minutes` 60, cron gửi một thẻ mỗi 60 phút; khớp `settings`. Thẻ `vocab-cron` trên popup và danh sách được kiểm lại ở Phase 11.

## Câu hỏi mở (đề xuất kèm theo)

1. Nối job nào? Đề xuất: chỉ `content-studio-source-digest`; `dk-discover` bật khi job đó chạy lại.
2. Token để ở `.env` với `env_passthrough` (D39) hay đọc từ Keychain trong script? Đề xuất: theo D39; Keychain chỉ khi operator không muốn agent thấy token publish.
3. Có cần link tới Discord không? Đề xuất: không link. Nếu muốn, operator cho id server Discord `in_a_day` để dựng `https://discord.com/channels/<server>/1571822972681855017`.
4. Token publish: dùng lại token publish hiện có hay tạo token riêng cho Hermes? Đề xuất: dùng lại, theo "không token mới" của plan.
