# Báo cáo cook: script theo dõi mức dùng

Branch `usage-report`, worktree `/Users/onedayin20902/personal/os-widget-wt/usage-report`.

## Đã làm
- `scripts/usage-report.sh [YYYY-MM-DD] | --input <file> | --self-check`: phần Cloudflare qua GraphQL (`workersInvocationsAdaptive`), phần Supabase qua `psql` phiên chỉ đọc; in dòng `usage date=... verdict=...`.
- Mẫu `scripts/testdata/usage-ok.json`, `usage-warn.json`, `usage-fail.json`; `--self-check` chạy cả ba và kiểm verdict.
- Bí mật đọc từ Keychain hoặc biến môi trường trong chính lệnh, token đi qua file header chỉ user đọc; thiếu account ID thì thử đọc qua GraphQL và đòi đúng một account.
- `reports/usage-week.md`: lệnh hằng ngày, nguồn, hạn mức, hàng đầu tiên (phần Supabase).

## Kiểm
- `bash -n` và `shellcheck` sạch; `--self-check` 3/3 PASS; `--input usage-ok.json` đúng kết quả mong đợi ghi ở đầu script.
- Chạy thật phần Supabase cho 2026-11-27: DB 12.736.179 byte (2,4% của 500 MB), 47 sự kiện trong ngày.
- grep bí mật trên diff và báo cáo: rỗng. Không còn tiến trình chạy.

## Còn lại
- Phần Cloudflare chưa chạy thật: chưa có token trong Keychain. Tên trường GraphQL chưa kiểm với schema thật; nếu sai, script dừng và in tên trường thiếu.
- Hạn mức dung lượng DB 500 MB chưa đối chiếu với trang Billing.
- Mục Keychain `os-widget-supabase-db` chỉ chứa mật khẩu trần, không phải URI; script xử lý cả hai dạng, host mặc định là session pooler.
- Lúc dò định dạng mục Keychain, một lệnh của tôi lỡ in mật khẩu DB ra bảng điều khiển của phiên này (không vào file hay commit). Nên xoay mật khẩu nếu operator coi bảng điều khiển là không riêng tư.
