# Báo cáo cook: circuit breaker và giới hạn tần suất khi server lỗi

Nhánh `sync-circuit-breaker`, worktree `/Users/onedayin20902/personal/os-widget-wt/sync-circuit-breaker`, gốc `db1ab1a`, commit mã `8dca748`. Chưa merge, chưa push.

## Kết quả

App ngừng gọi dồn khi server lỗi: circuit mở sau 5 vòng hỏng liên tiếp, nghỉ có jitter rồi chạy đúng một vòng thử; token sai chặn mọi vòng tự động trừ một vòng thử mỗi 30 phút; mỗi request tới Worker lấy một token của bucket 20 / 1 mỗi 6 giây; Realtime nối lại có jitter và tối đa 20 lần mở socket mỗi giờ. Các con số đúng D45 "A", không đổi.

## Kiểm

- `swift test` (OSWidgetKit): trước 206 pass, sau 237 pass (31 test mới, tính cả từng ca tham số là các test con của Swift Testing).
- `cargo test --workspace`: 206 pass, không sửa gì ở crates.
- `xcodegen generate` và `xcodebuild ... CODE_SIGNING_ALLOWED=NO build`: BUILD SUCCEEDED. Không còn tiến trình build nào chạy.
- Không thấy test chập chờn: bộ test chạy toàn bộ hơn mười lần (kể cả trong kiểm đột biến), các test không bị đột biến đều pass mỗi lần.

## Thay đổi

- `Sync/CircuitBreaker.swift` (mới): struct thuần, nhận `now` và hệ số jitter qua tham số. Trạng thái `closed`, `open(until:)`, `halfOpen`, `authBlocked(until:)`. Nghỉ lần mở thứ k là `min(30 × 2^k, 900) × jitter`; `Retry-After` làm nghỉ ít nhất `min(Retry-After, 900)`. Thành công đưa về `closed`, k về 0. `reset()` khi đổi cấu hình, `didWake()` khi máy thức, `allowTrialNow` cho nút "Thử lại ngay".
- `Sync/RequestBudget.swift` (mới): token bucket thuần, đếm token nguyên theo chu kỳ nạp nên không lệch số thực.
- `Sync/APIClient.swift`, `Sync/HTTPTransport.swift`: `HTTPResponse` mang `retryAfter` (đọc header `Retry-After` dạng giây); 429 hoặc 503 có `Retry-After` ném `APIError.throttled(status:retryAfter:)` (tạm thời, như 429/503 thường). 429/503 không có header vẫn là `.status(code)` như cũ.
- `Sync/SyncEngine.swift`: hỏi breaker trước mỗi vòng (vòng bị chặn không gọi server, vẫn phát trạng thái hiện có); mỗi request lấy token, hết token thì vòng dừng trước request kế, log `sync.rate_limited wait_ms=<n>` và hẹn chạy lại khi có token; log `sync.circuit state=<...> failures=<n> cooldown_s=<n>` khi breaker đổi trạng thái; khi circuit mở thì hẹn đúng một lần chạy ở cuối thời gian nghỉ thay cho backoff 2–60 s. Thêm `settingsChanged()`, `didWake()`, `retryNow()`.
- `Sync/SyncStatus.swift`: `serverUnreachable` thêm `retryAt: Date? = nil`; câu chữ thêm " · thử lại lúc HH:MM" khi có; `offersRetry` cho `serverUnreachable` và `authFailed`. `next()` không đổi. Circuit mở được báo `serverUnreachable` ngay, không chờ ngưỡng 120 s.
- `Sync/RealtimeSignal.swift`: backoff nhân jitter; đếm lần mở socket trong cửa sổ trượt 60 phút, quá 20 thì log `realtime.reconnect_limited` và chờ tới khi `syncSucceeded()` được gọi hoặc lần mở cũ nhất ra khỏi cửa sổ.
- `App/MenuBar/StatusMenu.swift`: mục "Thử lại ngay" dưới dòng trạng thái khi `offersRetry`.

## Lệch khỏi danh sách file của phase

- `App/SyncWiring.swift` và `App/MenuBar/MenuBarController.swift` cũng phải sửa, vì đây là nơi nối engine với app: gọi `engine.didWake()` khi máy thức, `engine.settingsChanged()` khi đổi URL Worker hoặc token, báo `realtime.syncSucceeded()` khi một vòng thành công, và truyền hành động "Thử lại ngay" vào `StatusMenu`. Không đổi gì khác trong hai file này.
- Test `Retry-After` của `APIClient` nằm trong `CircuitBreakerTests.swift` (không sửa `APIClientTests.swift`, ngoài danh sách).
- Transport giả đếm request và đổi được phản hồi (`ScriptedTransport`) khai báo cuối `SyncEngineTests.swift` để không sửa `SyncTestSupport.swift`.

## Test cũ đã sửa

- `retriesBackOffAndResetAfterSuccess`: chỉ thêm `networkUp: { false }`, dãy giữ nguyên `[2, 4, 8, 16, 32, 60, 60, 2]`. Lý do: với mạng có, vòng thứ 5 hỏng giờ mở circuit nên backoff 2–60 s không bao giờ tới 32 và 60. Không có path thì lỗi không đếm vào circuit và backoff vòng chạy đủ dãy cũ. Dãy mới khi có mạng (`[2, 4, 8, 16, 30]`, 30 là thời gian nghỉ của circuit) nằm ở test mới `fourFailedRoundsKeepCallingAndTheFifthOpensTheCircuitForThirtySeconds`.
- `makeEngine` của test nhận thêm `transport` và cố định jitter bằng 1. Không test cũ nào khác phải sửa. Test `refusedTokenPublishesAuthFailedAndLogsTheStateOnceOverTwoRounds` (Phase 1) ban đầu treo vì vòng hai bị chặn không phát trạng thái; đã sửa engine (vòng bị chặn vẫn phát trạng thái hiện có) thay vì sửa test.

## Test mới

Engine (fake clock, jitter 1): 4 vòng hỏng vẫn gọi server, vòng 5 mở, nghỉ 30 s, trigger trong lúc nghỉ không gọi server; mỗi vòng thử hỏng nghỉ 60, 120 … chặn 900 s, thành công thì lần mở sau lại 30 s; `Retry-After` 120 và 3600 ở vòng hỏng thứ 5 cho 120 s và 900 s; `Retry-After` dưới ngưỡng hoãn vòng thử lại và chặn trigger; 401 chặn trigger, đúng một vòng thử sau 30 phút, đổi cấu hình thì chạy ngay; "Thử lại ngay" chạy vòng thử; không có path không mở circuit; 404 và body hỏng không mở circuit; thức dậy đặt lại đoạn lỗi và bộ đếm; 25 thao tác lúc t = 0: 20 đi ngay, 5 chờ, thao tác 21 đi lúc t = 6 s, không mất thao tác nào. Thuần: `CircuitBreakerTests` (gồm jitter 0,8 và 1,2 cho 24 s và 36 s), `RequestBudgetTests`. Realtime: lần mở thứ 21 trong một giờ không xảy ra, sau `syncSucceeded()` thì mở lại; lần mở cũ ra khỏi cửa sổ thì không bị chặn.

Các test mới dùng API mới (`CircuitBreaker`, `RequestBudget`, tham số `jitter`, `retryAt`) nên không biên dịch được trên mã cũ. Thay vào đó đã kiểm đột biến, khôi phục file sau mỗi lần:
- Ngưỡng 5 thành 6: 8 test hỏng (cả thuần lẫn engine).
- Bỏ chặn vòng khi circuit mở: 5 test engine hỏng.
- Tắt budget: test budget của engine hỏng.
- Tắt giới hạn Realtime: test lần mở thứ 21 hỏng.
- Bỏ đặt lại đoạn lỗi khi thức: test thức dậy hỏng.
- Đếm mọi lỗi khi có mạng (thay `&&` bằng `||`): 7 test hỏng.

## Hai ghi chú của review Phase 1

- Máy ngủ: chọn đặt lại khi thức. `didWake()` xoá đoạn lỗi của `SyncStatus` (không còn cảnh báo nháy ngay sau khi thức) và bộ đếm vòng hỏng của breaker khi đang `closed`; circuit đang mở giữ nguyên thời gian nghỉ (lỗi trước khi ngủ là thật, nhưng sau một giấc dài thời gian nghỉ thường đã hết nên vòng thức dậy là vòng thử). Test `wakingStartsTheFailingStretchAndTheFailureCountOver` và `wakingForgetsTheFailuresCountedBeforeTheSleep`.
- Lỗi không tạm thời (404, giải mã): không đếm vào breaker, đúng phase (chỉ mạng, 408, 429, 5xx khi có path). Đó là câu trả lời của server, gọi lại không làm server nặng thêm, và các lỗi này vốn không hẹn thử lại (vòng kế là poll 5 phút). Test `answersThatAreNotTemporaryNeverOpenTheCircuit` (404, body hỏng). Phần báo trạng thái của Phase 1 giữ nguyên: 404 hoặc giải mã kéo dài từ 120 s vẫn hiện "Máy chủ không phản hồi", vì vẫn là server không trả lời đúng; không sửa `next()`.

## Quyết định nhỏ trong phạm vi

- Jitter nhân sau trần 15 phút, đúng công thức phase `min(30 × 2^k, 900) × jitter`, nên một lần nghỉ có thể tới 1080 s. `Retry-After` chặn ở 900 s rồi lấy giá trị lớn hơn giữa nó và thời gian nghỉ.
- Vòng thử thất bại vì lý do không đếm (mất path, 404) đóng circuit với bộ đếm 0, vì không chứng minh server hỏng; k chỉ về 0 khi thành công.
- Vòng thử của `authBlocked` hỏng vì lỗi khác 401/403 đưa về `closed` và đếm lỗi như thường.
- Thông báo trạng thái có "thử lại lúc HH:MM" hiện cả ở dải đầu danh sách (dùng chung `message()`), không chỉ menu.

## Câu hỏi chưa giải quyết

Không có. Kiểm trên app thật (URL Worker sai 10 phút, đếm request) thuộc Phase 6.
