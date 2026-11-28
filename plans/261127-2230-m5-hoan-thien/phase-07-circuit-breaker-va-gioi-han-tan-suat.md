---
phase: 7
title: "Circuit breaker và giới hạn tần suất khi server lỗi"
status: completed
priority: P1
effort: "4h"
dependencies: [1]
---

# Phase 7: Circuit breaker và giới hạn tần suất khi server lỗi

Client. MacBook. Mở sau khi Phase 1 đã merge (cùng sửa `Sync/SyncEngine.swift`). Chỉ sửa mã và test; kiểm trên app thật ở Phase 6.

## Goal

Khi Worker hoặc Supabase lỗi, app ngừng gọi dồn: mở circuit sau vài vòng hỏng, chờ có jitter rồi thử một lần, và giới hạn số request mỗi phút kể cả kết nối lại Realtime (quyết định D43 của operator: "Chúng ta cũng phải support circuit breaker và rate limit khi server lỗi").

## Hiện trạng (đã đọc mã)

- `SyncEngine` (`Sync/SyncEngine.swift`): vòng hỏng vì lỗi tạm thời (`APIError.isTemporary`: mạng, 408, 429, 5xx) hẹn thử lại sau 2, 4, 8 … tối đa 60 giây (`ReconnectPolicy(initial: 2 s, maximum: 60 s)`), không có jitter, đặt lại khi thành công. Test `retriesBackOffAndResetAfterSuccess` khoá dãy `[2, 4, 8, 16, 32, 60, 60, 2]`.
- Mọi trigger khác chạy một vòng ngay, bỏ qua backoff: tín hiệu Realtime, join lại Realtime, mạng có lại, máy thức, thao tác mới trong hàng đợi, đổi cấu hình, poll 5 phút (doc của `SyncEngine`: "any other trigger runs a round straight away"). Cùng test trên gọi `engine.sync()` bảy lần liên tiếp khi server hỏng và cả bảy lần đều gọi server.
- 401 và 403: ghi `sync.auth_failed`, không hẹn thử lại, nhưng trigger khác vẫn gọi server.
- Một vòng gọi nhiều request: gửi hàng đợi (mỗi thao tác một request), `GET /events` theo trang 100, đôi khi `GET /items`.
- `RealtimeSignal` (`Sync/RealtimeSignal.swift`): nối lại sau 1, 2, 4 … tối đa 60 giây, không jitter, không giới hạn số lần mỗi giờ; mỗi lần join được thì phát một tín hiệu sync.
- `APIClient` không đọc header phản hồi (`Retry-After`).

## Thiết kế (phần thêm)

1. **`CircuitBreaker`** (struct thuần trong `OSWidgetKit/Sync/`, nhận `now` và nguồn ngẫu nhiên để test):
   - `closed`: mọi vòng chạy. Đếm vòng hỏng liên tiếp vì lỗi tạm thời trong khi máy có mạng; **5** vòng hỏng liên tiếp thì chuyển `open`.
   - `open`: không vòng nào gọi server, kể cả từ trigger. Thời gian nghỉ lần mở thứ k (k từ 0) là `min(30 s × 2^k, 15 phút)` nhân hệ số jitter ngẫu nhiên đều trong [0,8; 1,2]. 429 hoặc 503 có `Retry-After` (giây) thì nghỉ ít nhất bằng giá trị đó, tối đa 15 phút.
   - `halfOpen`: hết thời gian nghỉ thì chạy đúng một vòng thử (vòng sync bình thường). Thành công thì `closed`, k về 0, bộ đếm về 0. Hỏng thì `open` với k + 1.
   - Trigger tới khi `open` được ghi nhận thành "cần sync" và gộp vào vòng thử; không chạy thêm vòng nào.
   - Đổi cấu hình (URL hoặc token) đặt lại breaker về `closed`. Mạng có lại không đặt lại breaker (lỗi nằm ở server).
2. **Token sai** (401, 403): trạng thái `authBlocked`: không vòng tự động nào gọi server cho tới khi đổi cấu hình, trừ một vòng thử mỗi **30 phút** (phòng khi token được xoay lại ở Worker). Menu có "Thử lại ngay" chạy một vòng thử ngay.
3. **Giới hạn tần suất request** (token bucket thuần): dung lượng **20** request, nạp lại **1 request mỗi 6 giây** (10 mỗi phút). Mỗi request HTTP tới Worker lấy một token; hết token thì vòng dừng sau request hiện tại, hẹn chạy tiếp khi có token, không bỏ thao tác nào. Dùng thật: một vòng poll 1 đến 2 request mỗi 5 phút; năm mục tới cùng lúc khoảng 5 đến 10 request, nằm trong dung lượng.
4. **Realtime**: backoff nối lại thêm jitter như trên (hệ số [0,8; 1,2]); tối đa **20** lần mở socket mỗi 60 phút (cửa sổ trượt); quá thì dừng nối lại tới khi một vòng sync thành công hoặc hết cửa sổ. Khi circuit `open` hoặc `authBlocked`, tín hiệu sau join không mở vòng mới (đã có ở mục 1).
5. **Trạng thái và log.** Circuit `open` hoặc `halfOpen` hiển thị như `serverUnreachable` của Phase 1 (kèm giờ thử lại kế tiếp ở menu); `authBlocked` là `authFailed`. Log khi đổi trạng thái: `sync.circuit state=<closed|open|half_open|auth_blocked> failures=<n> cooldown_s=<n>`; `sync.rate_limited wait_ms=<n>` khi phải chờ token; `realtime.reconnect_limited` khi chạm giới hạn giờ. Không ghi token hay URL.
6. Hàng đợi thao tác vẫn áp dụng vào kho ngay; chỉ việc gửi lên server chờ circuit.

## Files

- Create: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/CircuitBreaker.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/RequestBudget.swift`
- Modify: `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/SyncEngine.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/APIClient.swift` (đọc `Retry-After` vào `APIError`), `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/HTTPTransport.swift` (nếu header chưa tới được), `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/RealtimeSignal.swift`, `apps/macos/OSWidgetKit/Sources/OSWidgetKit/Sync/SyncStatus.swift` (của Phase 1)
- Create: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/CircuitBreakerTests.swift`, `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/RequestBudgetTests.swift`
- Modify: `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/SyncEngineTests.swift`, `apps/macos/OSWidgetKit/Tests/OSWidgetKitTests/RealtimeSignalTests.swift`
- Modify: `apps/macos/App/MenuBar/StatusMenu.swift` (dòng "thử lại lúc HH:MM", "Thử lại ngay")

## Steps

- [ ] `CircuitBreaker` và `RequestBudget` thuần, có `now` và jitter tiêm vào.
- [ ] `SyncEngine.sync()` hỏi breaker trước khi chạy vòng; mỗi request hỏi budget; vòng thử khi `halfOpen`.
- [ ] `APIError` mang `retryAfter` cho 429 và 503.
- [ ] `RealtimeSignal`: jitter và giới hạn 20 lần mỗi giờ.
- [ ] Menu: giờ thử lại và "Thử lại ngay".

## Tests (fake clock, jitter cố định)

- 4 vòng hỏng: vẫn `closed`; vòng thứ 5 hỏng: `open`, nghỉ 30 s; trigger trong lúc nghỉ không gọi server (đếm request của server giả là 0).
- Hết 30 s: đúng một vòng thử; hỏng thì nghỉ 60 s, rồi 120 s …, chặn ở 900 s; thành công thì `closed` và lần mở sau lại 30 s.
- Jitter: với hệ số 0,8 và 1,2, nghỉ là 24 s và 36 s.
- 429 với `Retry-After: 120` ở trạng thái `closed` sau 5 lần hỏng: nghỉ 120 s; `Retry-After: 3600`: nghỉ 900 s.
- 401: `authBlocked`; trigger không gọi server; 30 phút sau đúng một vòng thử; đổi cấu hình thì `closed` và chạy ngay.
- Mất mạng (không có path) không đếm vào 5 vòng hỏng.
- Budget: 25 request liên tiếp ở t = 0: 20 đi ngay, 5 chờ, request thứ 21 đi ở t = 6 s; vòng không mất thao tác nào của hàng đợi.
- Realtime: lần mở socket thứ 21 trong 60 phút không xảy ra; sau một vòng sync thành công thì nối lại được.
- Cập nhật `retriesBackOffAndResetAfterSuccess` theo hợp đồng mới (backoff của vòng vẫn 2, 4 … 60 s trước khi circuit mở; test ghi rõ dãy mới).

## Validation

- `cd apps/macos/OSWidgetKit && swift test` pass; build compile-only như Phase 1.
- Không đổi hành vi khi server khoẻ: các test sync cũ không phải sửa ngoài test backoff.
- Kiểm trên app thật ở Phase 6: URL Worker sai trong 10 phút cho dòng `sync.circuit state=open` và số request tới host đó (đếm từ log `sync.retry` và `sync.circuit`) không quá 10 mỗi phút.

## Risks

- Circuit mở quá lâu làm mục mới trễ: trần 15 phút; Realtime vẫn báo nhưng không mở vòng khi `open`, nên sau khi server khoẻ, mục tới chậm nhất khoảng 15 phút. Chấp nhận, vì lúc đó server đang hỏng.
- Budget chặn lần bắt kịp sau một ngày ngoại tuyến (nhiều trang `GET /events`): 20 request đầu đi ngay, phần còn lại 10 mỗi phút; 30 ngày sự kiện ở mức dùng hiện tại vẫn vài trang.
- Phase 1 và Phase 7 cùng sửa `SyncEngine.swift`: chạy nối tiếp.

## Rollback

Revert commit; app quay về backoff 2–60 s không circuit.
