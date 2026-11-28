# Review: circuit breaker và giới hạn tần suất khi server lỗi

Nhánh `sync-circuit-breaker` (head khi bắt đầu review `018b13a`), so với `main` tại `79f6eda`. Đạt sau hai sửa nhỏ trên nhánh; phase đánh dấu Completed.

## Kết luận

Mã khớp thiết kế của phase và các con số D45 "A": 5 vòng hỏng liên tiếp khi có mạng thì mở; nghỉ `min(30 s × 2^k, 15 phút)` nhân jitter đều trong [0,8; 1,2]; 429/503 có `Retry-After` nghỉ ít nhất bằng giá trị đó, chặn ở 15 phút; 401/403 chặn tới khi đổi cấu hình, thử lại mỗi 30 phút, có "Thử lại ngay"; bucket 20 request rồi 1 mỗi 6 giây; Realtime tối đa 20 lần mở socket mỗi 60 phút (cửa sổ trượt). Log `sync.circuit`, `sync.rate_limited`, `realtime.reconnect_limited` không chứa token hay URL.

## Phát hiện và sửa

1. **Engine đã thả vẫn gọi server sau thời gian nghỉ** (sửa `23a7012`). `scheduleRetry` giữ engine mạnh trong suốt lần ngủ, nay có thể tới 30 phút, nên engine đã được thả vẫn sống tới cuối lần nghỉ rồi chạy một vòng gọi server. Sửa bằng `[weak self]`. Test mới `aRetryScheduledBeforeTheEngineIsReleasedNeverCallsTheServer` hỏng trên mã cũ (engine chưa được giải phóng, server bị gọi lần hai) và pass sau khi sửa.
2. **Giới hạn nối lại Realtime bị mở lại khi server đang hỏng** (sửa `a94e9ef`, chỉ ở wiring). `SyncWiring` gọi `realtime.syncSucceeded()` với mọi trạng thái `.ok`. Nhưng engine phát trạng thái sau mọi vòng: vòng hỏng khi đoạn lỗi chưa tới 120 s giữ `.ok(lastSuccess:)` cũ, vòng bị circuit chặn phát lại trạng thái hiện có. Vì vậy bốn vòng hỏng đầu tiên đều xoá bộ đếm 20 lần mỗi giờ, trái với "tới khi một vòng sync thành công". Sửa: chỉ gọi khi `lastSuccess` mới hơn lần trước. Mã App không có target test; kiểm bằng đọc và build compile-only.

Thêm test `tryingAgainNowSeveralTimesWhileTheServerFailsRunsOneTrial`: ba lần "Thử lại ngay" cùng lúc khi server hỏng chỉ gọi server một lần (vòng thử hỏng thì circuit mở lại 60 s và vòng chạy tiếp bị chặn).

## Kiểm theo brief (đọc mã)

- **Rò timer, task khi thả engine:** retry đã sửa (mục 1). `RealtimeSignal.waitForLimit` huỷ timer sau khi chờ xong; khi `stop()` huỷ `runTask`, vòng `for await` của `AsyncStream` kết thúc theo huỷ nên timer cũng bị huỷ. `deinit` của engine vẫn `finish()` luồng trạng thái.
- **UI trên main actor:** `StatusMenu`, `SyncStatusModel`, `SyncRuntime` đều `@MainActor`; `statusTask` tạo trong `SyncRuntime` nên `status.update` chạy trên main actor; nút "Thử lại ngay" chỉ tạo `Task` gọi actor engine.
- **Không bỏ request khi hết budget:** `request(_:)` lấy token trước khi gọi; hết token thì ném `rateLimited` trước request, thao tác chưa được `complete` nên vẫn trong hàng đợi; vòng hẹn chạy lại sau đúng thời gian còn lại. Test engine 25 thao tác: 20 đi, 5 còn trong hàng đợi, thao tác 21 đi lúc t = 6 s.
- **`Retry-After` trên 15 phút bị chặn:** `open` và `holdUntil` đều lấy `min(retryAfter, 900)`; test 3600 → 900.
- **"Thử lại ngay" đúng một vòng:** lần bấm thêm khi vòng thử đang chạy chỉ đặt `rerunRequested`; vòng chạy sau đó gặp circuit đã mở lại nên không gọi server (test mới). Nếu vòng thử thành công thì vòng chạy sau là vòng thường với server đã khoẻ, chấp nhận được.

## Các lệch supervisor đã chấp nhận, đã kiểm

1. `SyncWiring.swift`, `MenuBarController.swift`: chỉ là wiring (`didWake`, `settingsChanged`, `syncSucceeded`, `retryNow`, truyền hành động vào `StatusMenu`). Đạt.
2. `retriesBackOffAndResetAfterSuccess` chỉ thêm `networkUp: { false }`, dãy giữ nguyên; dãy khi có mạng `[2, 4, 8, 16, 30]` nằm ở test mới. Đạt.
3. Jitter nhân sau trần 15 phút, nên một lần nghỉ dài nhất là 900 × 1,2 = 1080 s. Đây đúng công thức của phase `min(30 s × 2^k, 15 phút) × jitter`, là phương án D45 "A" đã chọn; `Retry-After` thì chặn đúng 900 s trước khi so với thời gian nghỉ.
4. Vòng bị chặn phát lại `tracking.status` không đổi, không ghi log `sync.status`, nên không nháy trạng thái. Đạt (xem thêm mục 2 ở trên về tác dụng phụ ở wiring, đã sửa).
5. `didWake` xoá `failingSince` và bộ đếm khi `closed`, circuit mở giữ nguyên thời gian nghỉ; 404 và body hỏng không đếm. Các test là thật: `wakingStartsTheFailingStretchAndTheFailureCountOver` (4 vòng hỏng, thức, 1 vòng hỏng: trạng thái vẫn `nil`, không có `sync.circuit`), `wakingForgetsTheFailuresCountedBeforeTheSleep`, `answersThatAreNotTemporaryNeverOpenTheCircuit` (404, body hỏng, 10 vòng đều gọi server, không mở). Hai test thức dậy hỏng dưới đột biến ngưỡng ở dưới.

## Kiểm đột biến (của reviewer)

- Nạp budget 6 s → 5 s: hỏng `twentyFiveRequestsAtOnceSendTwentyAndTheTwentyFirstGoesSixSecondsLater`, `tenRequestsAMinuteOnceTheBurstIsSpent`, `aRoundOutOfBudgetStopsAndTheRestIsSentLaterWithoutLosingAnAction`.
- Ngưỡng 5 → 4: hỏng ít nhất 7 test (đã đọc 20 dòng lỗi đầu), gồm `fourFailedRoundsStayClosedAndTheFifthOpensForThirtySeconds`, `fourFailedRoundsKeepCallingAndTheFifthOpensTheCircuitForThirtySeconds`, `eachFailedTrialDoublesThePauseUpToFifteenMinutesAndSuccessStartsOver`, `retryAfterOnTheFifthFailureSetsThePause` (cả hai ca), `tryingAgainNowRunsTheTrialAtOnce`, hai test thức dậy.
- Khôi phục file sau mỗi lần; bộ test lại pass.

## Kiểm

- `swift test` trên nhánh: 237 → 239 pass.
- `xcodegen generate` và `xcodebuild -scheme OSWidget -configuration Debug CODE_SIGNING_ALLOWED=NO build` trên nhánh: BUILD SUCCEEDED.
- Sau merge vào `main`: xem tin nhắn gửi supervisor (cargo, swift, build).

## Ghi chú không chặn

- `Retry-After` dạng ngày giờ HTTP bị bỏ qua: 429/503 khi đó là lỗi tạm thời thường, vẫn đếm vào circuit. Worker hiện không gửi dạng này.
- Vòng dừng vì hết budget không phát trạng thái; vòng hẹn lại sẽ phát. Không ảnh hưởng hiển thị.
- Kiểm trên app thật (URL Worker sai 10 phút, đếm request) thuộc Phase 6.

## Câu hỏi chưa giải quyết

Không có.
