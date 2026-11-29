# Bên gửi S1: nhóm agent blog thông báo cho widget

Đề xuất workflow cho repo `cris_blog`, chờ operator duyệt. Chưa tạo gì trong repo blog, chưa đặt secret, chưa gọi server thật.

## Quyết định áp dụng

Operator chọn phương án A (D38): khi GitHub App mở PR bài mới (nhánh `agent/post/<slug>`), một workflow gửi một thông báo `cris-blog`, liên kết tới PR, `dedupe_key` `blog:<slug>:pr`, token ở secret `OS_WIDGET_PUBLISH_TOKEN`. Biến thể "sau khi deploy" không được chọn. `workflow_dispatch` được giữ để pha nghiệm thu chạy tay.

## Kết quả tra repo blog (chỉ đọc)

| Câu hỏi | Kết luận | Bằng chứng |
|---|---|---|
| Sự kiện nào bắn khi App mở PR | `pull_request` loại `opened` (và `reopened` nếu mở lại). Token cài đặt của GitHub App, khác `GITHUB_TOKEN`, nên PR do App mở có kích hoạt workflow. | `ci.yml` (`on: pull_request`) và `preview.yml` (`types: [opened, synchronize, reopened, closed]`) đã chạy trên đúng các PR này; `docs/operations.md` ghi "CI chạy trên PR, một Worker Preview chỉ đọc hiển thị bài". |
| Workflow đọc được secret không | Có, vì App mở nhánh trong cùng repo, không phải fork. Workflow vẫn kiểm `head.repo.full_name == github.repository` (giống `preview.yml`) để PR từ fork không bao giờ chạy bước gửi. | `preview.yml` dòng `if: ... head.repo.full_name == github.repository`; `contents: read` đủ cho workflow này. |
| CI của repo có chặn file workflow mới không | Không. `check:agent-content` chỉ chạy khi `github.head_ref` bắt đầu bằng `agent/`, và chỉ cho nhánh đó thêm hoặc sửa `src/content/posts/*.mdx`, `src/content/series/*.md`. File workflow đi trên nhánh thường (ví dụ `chore/notify-os-widget`), nên không dính. | `ci.yml` bước "Agent content follows the agent contract"; `scripts/check-agent-content.ts`. |
| App có tự sửa được workflow không | Không: App không có quyền Workflows, GitHub từ chối mọi commit chạm `.github/workflows/`. Vì vậy file phải do operator thêm. | `docs/operations.md` mục MCP cho agent viết bài. |
| Workflow phải nằm ở đâu để chạy | Trên `main`: nhánh `agent/post/*` tách từ `main`, và sự kiện `pull_request` dùng file workflow của merge commit. Phải merge PR thêm workflow trước khi bài đầu tiên được mở. | Hành vi chuẩn của GitHub Actions. |

Lưu ý: merge PR thêm workflow vào `main` kích hoạt `deploy.yml` (push lên `main`), đây là quy trình bình thường của repo blog.

## Nội dung workflow đề xuất

File: `.github/workflows/notify-os-widget.yml` trong `cris_blog`.

- Một job `notify`, `continue-on-error: true`, `permissions: contents: read`, chạy khi `workflow_dispatch` hoặc (`agent/post/*` và cùng repo). PR loạt `agent/series/*` không gửi.
- Tiêu đề lấy từ frontmatter `title` của `src/content/posts/<slug>.mdx` ở commit đầu nhánh PR (checkout thưa, chỉ thư mục `src/content/posts`, không cài và không chạy script của PR); thiếu thì dùng slug. Xuống dòng đổi thành khoảng trắng.
- Giá trị từ sự kiện (tên nhánh, slug nhập tay) đi qua biến môi trường, không nội suy thẳng vào lệnh shell; slug phải khớp `^[a-z0-9]+(-[a-z0-9]+)*$`.
- Envelope dựng bằng `jq -n --arg`; `curl` in mã HTTP và `id` mục, không in token. 200 và 201 là thành công.
- Lần chạy tay: `url` là trang Actions của lần chạy; `dedupe_key` vẫn là `blog:<slug>:pr`, nên chạy tay với slug đã có PR trả 200 mà không tạo mục mới (dùng slug thử để tạo mục thử).

```yaml
name: Notify os-widget

# Sends one notification to os-widget when the GitHub App opens a post PR (branch agent/post/<slug>).
# Manual run: Actions -> Notify os-widget -> Run workflow, with a slug.
# The send is its own job with continue-on-error, so a failed send never fails the PR checks.

on:
  pull_request:
    types: [opened, reopened]
    branches: [main]
  workflow_dispatch:
    inputs:
      slug:
        description: Post slug to announce (the manual run links to this Actions run)
        required: true
        type: string

permissions:
  contents: read

jobs:
  notify:
    # Same-repo agent post PRs only: fork PRs get no secrets, and series PRs are not announced.
    if: >-
      github.event_name == 'workflow_dispatch' ||
      (startsWith(github.head_ref, 'agent/post/') &&
       github.event.pull_request.head.repo.full_name == github.repository)
    runs-on: ubuntu-latest
    timeout-minutes: 5
    continue-on-error: true
    env:
      OS_WIDGET_SERVER: ${{ vars.OS_WIDGET_SERVER }}
      OS_WIDGET_PUBLISH_TOKEN: ${{ secrets.OS_WIDGET_PUBLISH_TOKEN }}
      HEAD_REF: ${{ github.head_ref }}
      INPUT_SLUG: ${{ inputs.slug }}
      EVENT_NAME: ${{ github.event_name }}
      PR_URL: ${{ github.event.pull_request.html_url }}
      RUN_URL: ${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}
    steps:
      - name: Check configuration
        run: |
          if [ -z "$OS_WIDGET_SERVER" ] || [ -z "$OS_WIDGET_PUBLISH_TOKEN" ]; then
            echo "::error::Set the repo variable OS_WIDGET_SERVER and the repo secret OS_WIDGET_PUBLISH_TOKEN."
            exit 1
          fi

      # Reads one text file; no repo script is installed or run.
      - uses: actions/checkout@fbc6f3992d24b796d5a048ff273f7fcc4a7b6c09 # v5
        with:
          ref: ${{ github.event.pull_request.head.sha || github.sha }}
          sparse-checkout: src/content/posts
          persist-credentials: false

      - name: Send the notification
        run: |
          set -u
          if [ "$EVENT_NAME" = workflow_dispatch ]; then
            slug="$INPUT_SLUG"; url="$RUN_URL"
          else
            slug="${HEAD_REF#agent/post/}"; url="$PR_URL"
          fi
          if ! printf '%s' "$slug" | grep -Eq '^[a-z0-9]+(-[a-z0-9]+)*$'; then
            echo "::error::Invalid slug."; exit 1
          fi

          # Post title from the frontmatter; fall back to the slug. A title is one line.
          title=$(yq --front-matter=extract '.title' "src/content/posts/${slug}.mdx" 2>/dev/null || true)
          title=$(printf '%s' "$title" | tr '\r\n' '  ' | sed -E 's/^ +//; s/ +$//')
          if [ -z "$title" ] || [ "$title" = null ]; then title="$slug"; fi

          payload=$(jq -n --arg title "$title" --arg url "$url" --arg key "blog:${slug}:pr" '{
            v: 1, kind: "notification", source: "cris-blog", priority: "normal",
            title: $title, summary: "Bài mới chờ duyệt", url: $url,
            ttl: 604800, dedupe_key: $key, body: {}
          }')

          status=$(curl -sS -o response.json -w '%{http_code}' --max-time 20 \
            -X POST "${OS_WIDGET_SERVER%/}/items" \
            -H "Authorization: Bearer ${OS_WIDGET_PUBLISH_TOKEN}" \
            -H 'Content-Type: application/json' \
            --data "$payload") || status=000
          echo "os-widget responded HTTP ${status} for blog:${slug}:pr"
          jq -r '"item id: \(.id // "-")"' response.json 2>/dev/null || true
          case "$status" in 200|201) ;; *) exit 1 ;; esac
```

## Việc của operator (sau khi duyệt)

1. Trong repo blog, Settings → Secrets and variables → Actions: đặt secret `OS_WIDGET_PUBLISH_TOKEN` (token publish) và biến `OS_WIDGET_SERVER` (URL Worker, không có dấu `/` cuối).
2. Tạo nhánh thường `chore/notify-os-widget` từ `main` (không dùng tiền tố `agent/`).
3. Thêm file `.github/workflows/notify-os-widget.yml` với nội dung ở trên; commit theo quy ước của repo blog.
4. Mở PR vào `main`, đợi CI xanh, merge theo quy trình repo blog.
5. Báo supervisor "file và secret đã có". Bước kiểm:
   - `workflow_dispatch` với slug thử (ví dụ `thu-widget-notify`): kỳ vọng log "HTTP 201", một mục `cris-blog` trên app, `popup.shown` trong 5 giây trên MacBook.
   - Chạy lại cùng slug: kỳ vọng "HTTP 200", cùng `id`, không có mục thứ hai.
   - Với PR thật `agent/post/<slug>`: kiểm một lần khi bài đầu tiên được mở.
6. Dọn: `DELETE /items/{id}` bằng token client cho mục thử; đóng PR thử nếu có.

Gỡ: xoá file workflow, secret và biến trong repo blog; os-widget không có gì để gỡ.

## Kiểm cục bộ đã chạy

- `actionlint` (đã cài): không báo lỗi. Phân tích YAML bằng PyYAML: hợp lệ.
- Envelope dựng bằng đúng lệnh `jq` ở trên, đưa qua `os-widget publish --file - --dry-run` (dùng `envelope::parse` của Worker): slug mẫu `circuit-breaker`, tiêu đề tiếng Việt, tiêu đề có xuống dòng, dấu nháy kép và gạch chéo ngược: tất cả hợp lệ. Tiêu đề còn xuống dòng bị từ chối ("must be a single line") và `ftp://` bị từ chối, đúng như workflow đã chặn.
- Chưa kiểm được: lệnh `yq` (không có trên máy này; runner `ubuntu-latest` có sẵn `yq` v4, nhưng sẽ chỉ được xác nhận ở lần chạy thử đầu) và POST thật. Nếu `yq` lỗi, tiêu đề rơi về slug và thông báo vẫn được gửi.
- Server không giới hạn độ dài `title`, nên không có giới hạn để kiểm.

## Kết quả kiểm trên live (2026-11-28)

Workflow `Notify os-widget` đã có trên `origin/main` của `cris_blog`, giống nội dung đã duyệt; secret `OS_WIDGET_PUBLISH_TOKEN` và biến `OS_WIDGET_SERVER` đã đặt (`git grep` chỉ thấy tham chiếu `secrets.`, không có giá trị). Không mở PR thử.

| Bước | Kết quả |
|---|---|
| `workflow_dispatch` slug `thu-widget-notify` (run 46114349642, 12:56:43 giờ Sài Gòn) | Log in "HTTP 201 for blog:thu-widget-notify:pr", mục `00f3e88e-7621-4fd7-bad5-934968d08fd2`. |
| Đọc lại bằng token client | Đúng một mục `source` `cris-blog`, `title` `thu-widget-notify` (workflow thủ công không có file bài nên dùng slug), `url` là trang Actions của lần chạy. |
| Popup trên MacBook | `popup.shown id=00f3e88e-… others=0 latency_ms=1181` (≤ 5000), lúc 12:56:54. |
| Chạy lại cùng slug (run 46114374709) | "HTTP 200", cùng `id`; `GET /items` vẫn một mục. |
| Dọn | `DELETE /items/00f3e88e-…` bằng token client: 204; `GET /items` không còn mục `cris-blog`. |

Phần còn chưa kiểm ở ngày này (PR thật `agent/post/<slug>`) đã được kiểm ngày 2026-11-29; xem mục "Kiểm với PR thật (2026-11-29)" bên dưới. Bước "Dọn mục thử và PR thử" đã làm ngày 2026-11-28: mục thử bị xóa (204), và không có PR thử nào được mở (lần thử dùng `workflow_dispatch`).

## Kiểm với PR thật (2026-11-29)

Bài đầu tiên do nhóm agent mở đã đi hết đường, nên ba điểm còn mở từ 2026-11-28 nay đã được xác nhận: tiêu đề lấy bằng `yq`, `url` là PR, và secret đọc được trên sự kiện `pull_request`. Tất cả kiểm chỉ đọc.

| Điểm kiểm | Kết quả |
|---|---|
| PR | https://github.com/duylongpro99/cris_blog/pull/16, nhánh `agent/post/rs-01-vi-sao-can-giam-sat-vien`, do `app/cris-blog-mcp` mở lúc 16:24:31 (giờ Sài Gòn). `gh pr view` xác nhận url, nhánh và tác giả. |
| Workflow `notify-os-widget.yml` run 46247259832 | Sự kiện `pull_request`, kết luận success. Log: "os-widget responded HTTP 201 for blog:rs-01-vi-sao-can-giam-sat-vien:pr" và "item id: c3576654-c82f-4b8f-861d-68eab50d50a8" (09:24:42 UTC). Đọc lại log lần nữa ngày 2026-11-29. |
| `GET /items` (supervisor quan sát) | Mục `c3576654-c82f-4b8f-861d-68eab50d50a8`, `source` `cris-blog`, `title` "Vì sao một người cần giám sát viên cho nhiều phiên" (từ frontmatter bài bằng `yq`, không phải slug), `url` là PR trên, `dedupe_key` `blog:rs-01-vi-sao-can-giam-sat-vien:pr`, tạo lúc 09:24:42 UTC. |
| Popup trên MacBook | `popup.shown id=c3576654-c82f-4b8f-861d-68eab50d50a8 others=0 latency_ms=1505` lúc 16:24:44, đọc lại bằng `log show`. |
| Secret | `git grep OS_WIDGET_PUBLISH_TOKEN` trong bản cục bộ của repo blog chỉ thấy tham chiếu `secrets.` (dòng 33), tên biến môi trường và lệnh kiểm rỗng (dòng 42, 43), và đối số Authorization dùng biến (dòng 79). Không có giá trị token. |

Mục này là thông báo thật cho bài thật, không phải mục thử: không xóa, và không đụng vào PR #16.

Kết luận: Phase 8 hoàn thành.
