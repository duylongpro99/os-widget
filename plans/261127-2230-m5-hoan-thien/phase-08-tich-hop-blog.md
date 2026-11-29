---
phase: 8
title: "Tích hợp nhóm agent blog"
status: completed
priority: P2
effort: "3h"
dependencies: []
---

# Phase 8: Tích hợp nhóm agent blog

Bên gửi thật S1 (PRD §5). Sửa repo khác và đặt secret GitHub là **[operator]**. Bắt đầu khi operator đã trả lời câu hỏi 2.

## Goal

Khi nhóm agent blog viết xong một bài, một thông báo `notification` có liên kết tới bài hiện trên app (popup, danh sách, widget).

## Context

Đọc (chỉ đọc) trong `/Users/onedayin20902/personal/agent/cris_blog` khi viết plan:

- Bài do agent từ xa viết qua Worker `cris-mcp` (`wrangler.mcp.jsonc`); mỗi lần ghi thành một pull request trên nhánh `agent/(post|series)/<slug>` do GitHub App mở; chủ blog đọc và merge bằng tay (trong repo blog: file operations.md của thư mục docs, mục "MCP cho agent viết bài"; file architecture.md của thư mục docs, "Luồng nhánh").
- Workflow `.github/workflows/deploy.yml` có job `ci`, `migrate`, `deploy`, `deploy-mcp`, chạy khi push lên `main`.
- Repo private trên gói free của GitHub; secret của Actions dùng được cho nhánh cùng repo.
- Hợp đồng os-widget: `POST /items` với `Authorization: Bearer <token publish>`, envelope ở architecture §3.1; `notification` body `{ "text": … }` tuỳ chọn; `url` phải `http(s)://`.

## Requirements

1. Theo câu hỏi 2 (đề xuất): một workflow mới trong `cris_blog`, chạy khi pull request được mở (và mở lại) từ nhánh `agent/post/**`, gửi `notification`: `source` `cris-blog`, `title` là tiêu đề bài (đọc frontmatter `title` của `src/content/posts/<slug>.mdx` ở nhánh PR, dự phòng là slug), `summary` "Bài mới chờ duyệt", `url` là liên kết pull request, `priority` `normal`, `dedupe_key` `blog:<slug>:pr`, `ttl` 7 ngày (mặc định). Workflow có thêm chạy tay (`workflow_dispatch`) với input `slug`, gửi cùng dạng mục với `url` là trang Actions của lần chạy; Phase 11 dùng nó để publish từ một máy khác (runner GitHub) trong khi MacBook ngoại tuyến (PRD §10.4).
2. Nếu operator chọn "sau khi deploy": bước sau job `deploy` gửi một mục cho mỗi bài mới thêm vào `main`, `url` là trang bài, `dedupe_key` `blog:<slug>:live`.
3. Gửi bằng `curl` với envelope dựng bằng `jq` (không cần Rust trong CI); token là secret `OS_WIDGET_PUBLISH_TOKEN`, URL Worker là biến `OS_WIDGET_SERVER`. Lỗi gửi không làm hỏng workflow chính (job riêng, `continue-on-error`), nhưng in mã trạng thái.
4. **[operator]** Đặt secret và biến trong repo blog; commit và mở PR trong repo blog theo quy trình của repo đó (CI chặn file ngoài bài trên nhánh `agent/*`, nên thay đổi đi trên nhánh thường).
5. Kiểm đầu-cuối: một PR thử trên nhánh `agent/post/<slug-thử>` (hoặc chạy lại workflow bằng `workflow_dispatch` với slug thử) tạo đúng một mục; mở lại PR không tạo mục thứ hai (200 cùng `id`).

## Files

- Ngoài repo này, **[operator]**: một file workflow mới trong `cris_blog/.github/workflows/` (tên do cook đề xuất, ví dụ `notify-os-widget.yml`).
- Create: `plans/261127-2230-m5-hoan-thien/reports/producer-blog.md` (cách nối, giờ kiểm, `id` mục, không ghi token).

## Steps

- [x] Viết nội dung workflow và trình supervisor để operator duyệt trước khi tạo file trong repo blog.
- [x] **[operator]** Tạo nhánh, file, secret, biến; merge theo quy trình repo blog.
- [x] Kiểm yêu cầu 5; ghi `popup.shown` trên MacBook.
- [x] Dọn mục thử (`DELETE /items/{id}` bằng token client) và PR thử. (Làm 2026-11-28: mục thử bị xóa, 204; không có PR thử vì lần thử dùng `workflow_dispatch`.)

## Validation

- `GET /items` có mục `source` `cris-blog` với `url` đúng; gửi lại không tạo mục mới.
- Popup trên MacBook hiện mục đó trong 5 giây sau lần gọi (log).
- `git -C /Users/onedayin20902/personal/agent/cris_blog grep -n "OS_WIDGET_PUBLISH_TOKEN"` chỉ ra tham chiếu `secrets.`, không có giá trị.

## Risks

- Secret không có trong PR mở bởi GitHub App nếu App là fork: App mở nhánh trong cùng repo, nên có; kiểm ở yêu cầu 5.
- Tiêu đề bài có ký tự đặc biệt: `jq --arg` lo việc escape; `title` không được có xuống dòng (architecture §3.1), nên thay xuống dòng bằng khoảng trắng.

## Rollback

**[operator]** Xoá file workflow và secret trong repo blog. Không có gì để gỡ ở os-widget.
