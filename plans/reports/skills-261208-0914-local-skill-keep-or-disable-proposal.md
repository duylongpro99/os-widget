# Đề xuất giữ hoặc tắt skill local của dự án

Ngày 2026-12-08. Đề xuất giữ 31 skill, tạm tắt 10 skill (bật lại khi tới việc cần) và tắt 68 skill, trên tổng 109 skill trong `.claude/skills/`. Chưa đổi gì trong repo, chờ chủ dự án duyệt.

## Dữ liệu đã đọc

- **Lịch sử session:** 178 transcript của dự án, gồm 163 session chính và 15 session subagent, từ 2026-11-22 tới 2026-12-08, trong `~/.claude/projects/-Users-onedayin20902-personal-os-widget/`. Đã đếm hai nguồn: lệnh gọi tool `Skill` và slash command người dùng gõ, kể cả lệnh do session giám sát gửi sang session Herdr.
- **Dự án:** 385 commit, 18 plan, các report trong `plans/reports/`, `docs/roadmap.md`, `todo.md`, và hướng đi web app nhiều người dùng (Cloudflare, Clerk, gói ngôn ngữ).
- **Stack:** Rust (`crates/worker` chạy trên Cloudflare Workers, `crates/cli`), Supabase/Postgres, app menu bar và widget macOS bằng Swift/SwiftUI, cùng các demo thiết kế bằng HTML.
- **Phụ thuộc:** những skill mà các skill đang dùng có nhắc tới, và những skill được nhắc trong hooks, rules và agents.

## Mức dùng thực tế

Chỉ 18 skill local từng được gọi. 91 skill còn lại chưa được gọi lần nào trong 17 ngày.

| Skill | Gọi qua tool | Slash command | Số session |
|---|---:|---:|---:|
| ak-cook | 1 | 71 | 72 |
| ak-code-review | 1 | 55 | 56 |
| ak-plan | 3 | 9 | 11 |
| ak-journal | 8 | 0 | 6 |
| roadmap-supervisor | 3 | 2 | 5 |
| ak-debug | 0 | 3 | 3 |
| ak-project-management | 0 | 3 | 3 |
| ak-advise | 0 | 3 | 2 |
| ak-brainstorm | 0 | 2 | 2 |
| ak-skill-creator | 2 | 0 | 1 |
| ak-docs, ak-devops, ak-research | 0 | 1 mỗi skill | 1 |
| pr-review-loop | 1 | 0 | 1 |

`/loop` (98 lần) là lệnh có sẵn của Claude Code, không phải skill local.

## Nhóm 1: Giữ (31 skill)

**Đang dùng (15).** `ak-cook`, `ak-code-review`, `ak-plan`, `ak-journal`, `roadmap-supervisor`, `managed-session`, `pr-review-loop`, `ak-debug`, `ak-project-management`, `ak-advise`, `ak-brainstorm`, `ak-docs`, `ak-research`, `ak-devops`, `ak-skill-creator`. `managed-session` chưa được gọi trực tiếp, nhưng cả `roadmap-supervisor` lẫn `pr-review-loop` đều dựa vào nó để mở session Herdr.

**Các skill đang dùng có gọi tới (9).** `ak-scout`, `ak-test`, `ak-fix`, `ak-preview`, `ak-docs-seeker`, `ak-problem-solving`, `ak-ship`, `ak-git`, `ak-github`. Các skill cook, code-review, plan, debug và brainstorm chuyển việc sang nhóm này ở một số bước.

**Cho chặng tiếp theo (7).** Đó là web app trên Cloudflare dùng Clerk, schema Supabase cho gói ngôn ngữ, và app macOS.

- `ak-databases`: schema và migration Postgres cho gói ngôn ngữ và từ vựng theo người dùng.
- `ak-frontend-design` và `ak-ui-ux-pro-max`: giao diện web app và SwiftUI. Agent `ui-ux-designer` cũng nhắc tới `ak-ui-ux-pro-max`.
- `ak-mobile-development`: Swift/SwiftUI.
- `ak-security`: đăng nhập Clerk, quyền admin, secrets.
- `ak-deploy`: đưa web app lên Cloudflare.
- `ak-web-testing`: kiểm thử E2E cho web app.

## Nhóm 2: Tạm tắt, bật lại khi tới việc (10)

| Skill | Bật lại khi |
|---|---|
| ak-web-frameworks, ak-ui-styling, ak-react-best-practices | Chốt framework cho web app (Next.js, shadcn/Tailwind, React). |
| ak-mcp-builder | Làm mục "MCP cho agent sử dụng" trong `todo.md`. |
| ak-agent-browser | Cần chụp màn hình hoặc tự động hoá web app. `ak-debug` và agent `ui-ux-designer` có nhắc tới nó như công cụ tuỳ chọn. |
| ak-review-pr, ak-worktree, ak-issue-to-plan | Chuyển sang làm việc qua PR, issue và worktree. Hiện `pr-review-loop` đã lo phần review. |
| ak-explain, ak-diagram | Cần giải thích hoặc vẽ sơ đồ kiến trúc cho tài liệu. |

## Nhóm 3: Tắt (68)

Các skill này không hợp với stack hoặc chưa từng được gọi:

- **Media, đồ hoạ, 3D:** ak-ai-artist, ak-ai-multimodal, ak-hyperframes, ak-remotion, ak-media-processing, ak-shader, ak-threejs.
- **Marketing, thương hiệu, trang trình diễn:** ak-copywriting, ak-design, ak-show-off, ak-stitch, ak-page-builder, ak-enhance-ux-ax.
- **Stack hoặc dịch vụ không dùng:** ak-shopify, ak-payment-integration, ak-better-auth (đã chọn Clerk), ak-google-adk-python, ak-tanstack, ak-backend-development (chỉ phủ Node, Python, Go; worker viết bằng Rust), ak-frontend-development (MUI, TanStack Router), ak-mintlify, ak-llms, ak-webmcp, ak-agentize.
- **Sơ đồ và đọc tài liệu:** ak-excalidraw, ak-mermaidjs-v11, ak-tech-graph, ak-markdown-novel-viewer, ak-interview-docs, ak-folder-context, ak-document-skills.
- **Pipeline tự động lớn chưa dùng** (`roadmap-supervisor` đã thay vai trò này): ak-atoz, ak-bootstrap, ak-vibe, ak-orchestrate, ak-team, ak-codex-goal, ak-goal-warmup, ak-loop, ak-autoresearch, ak-deep-swe, ak-predict, ak-scenario, ak-xia.
- **Meta, báo cáo, tiện ích:** ak-agentkit, ak-help, ak-find-skills, ak-coding-level, ak-bro, ak-dogfood, ak-context-engineering, ak-fable-thinking, ak-ask, ak-sumup, ak-watzup, ak-handoff, ak-retro, ak-sowat, ak-proposal-review, ak-research-prompt, ak-project-organization, ak-plans-kanban.
- **Công cụ code và bảo mật khác:** ak-gkg (không hỗ trợ Rust hay Swift), ak-graphify, ak-repomix, ak-vault, ak-chrome-profile, ak-cti-expert.

Hooks, rules và agents có nhắc tới vài skill trong nhóm này: `ak-team`, `ak-vibe`, `ak-context-engineering` và `ak-ai-multimodal`. Đó đều chỉ là gợi ý dạng "dùng nếu có". Rule `skill-domain-routing.md` đã quy định bỏ qua skill không có, nên tắt chúng không làm hỏng luồng nào.

## Lợi ích

- **Danh sách skill ngắn đi khoảng 70%** (109 xuống còn 31), nên context lúc mở session giảm theo. Phần lớn 4% bạn thấy đến từ danh sách này.
- **Mô tả của skill đang dùng không còn bị cắt.** Danh sách hiện vượt ngân sách, nên nhiều skill chỉ còn tên, không còn mô tả (ví dụ `ak-scout`, `ak-preview`, `ak-mermaidjs-v11`). Khi danh sách ngắn lại, các skill còn lại hiện đủ mô tả, và Claude chọn skill đúng hơn.

## Cách làm, có thể hoàn tác

1. Chuyển thư mục của Nhóm 2 và Nhóm 3 từ `.claude/skills/` sang `.claude/skills-off/`. Claude Code không đọc thư mục này. Muốn bật lại skill nào thì chuyển thư mục của nó về.
2. Mở session mới và chạy `/context` để so phần Skills trước và sau.

Cần lưu ý hai điểm:

- `.claude/skills/` đang được theo dõi trong git (1768 file). Trong khi đó `.gitignore` có thay đổi chưa commit, thêm `.claude/*`. Nếu commit dòng đó cùng `git rm --cached`, git sẽ thôi theo dõi toàn bộ `.claude/`. Còn nếu giữ theo dõi, việc chuyển thư mục sẽ hiện ra dưới dạng file bị xoá hoặc đổi tên.
- Lệnh cập nhật AgentKit (`ak`) có thể cài lại đủ bộ skill. Nếu `ak` cho chọn bộ skill (kit composition), nên cấu hình ở đó để danh sách gọn không bị ghi đè.

## Câu hỏi còn mở

- Web app sẽ dùng framework nào? Câu trả lời quyết định có bật `ak-web-frameworks`, `ak-ui-styling` và `ak-react-best-practices` hay không.
- Có muốn tiếp tục để git theo dõi `.claude/` không? Thay đổi chưa commit trong `.gitignore` cho thấy bạn đang định bỏ.
- Bản AgentKit đang cài có cho chọn bộ skill không, hay mỗi lần cập nhật sẽ cài lại đủ 109 skill?
