# Báo cáo: icon Peek trên thanh menu

Nhánh `feat/peek-menu-bar-icon`. Icon thanh menu giờ là Peek (ảnh template 18 pt vẽ bằng Core Graphics), mỗi trạng thái có một animation ngắn khi trạng thái đổi.

## Đã làm
- `MenuBarIconState` (OSWidgetKit): `resolve(unreadCount:status:quietMode:isAnnouncing:)` theo thứ tự attention > offline > new > quiet > unread > idle; `showsBadge(unreadCount:)`; `shouldAnimate(from:to:reduceMotion:)`; `IdleBlinkSchedule` (trễ ngẫu nhiên 120–180 s, nguồn ngẫu nhiên được truyền vào).
- `PeekPose` / `PeekAnimation` (dữ liệu thuần): pose gồm đầu, kiểu mắt, nhìn, vẫy tay, nghiêng đầu, dấu "!", "z", vòng cung nét đứt, chấm badge. Keyframe lấy mẫu 30 fps; mọi animation kết thúc đúng ở pose nghỉ và dài tối đa 1,8 s (new 1,8 s, quiet 1,3 s, offline 1,5 s, attention 0,72 s, unread 0,4 s, blink 0,3 s).
- `PeekIconRenderer`: vẽ pose thành `NSImage` template, cache theo pose. Badge là chấm có viền trong suốt (cắt khỏi nét vẽ phía sau).
- `MenuBarIconAnimator`: chạy khung hình bằng một timer 30 fps, tự dừng khi xong; khi idle chỉ giữ đúng một timer chờ lần chớp kế tiếp. Reduce Motion: chỉ hiện pose nghỉ, không đặt timer, và phản ứng khi người dùng bật/tắt Reduce Motion.
- `MenuBarController`: `observeStore` theo dõi thêm `popupSettings.quietMode`; "new" bắt đầu khi `announcement.serial` đổi (cùng trigger với popup). Mô tả trợ năng giữ như cũ.

## Kiểm tra
- Viết test trước; lúc đầu không biên dịch được (chưa có kiểu) rồi chạy xanh. `swift test --filter MenuBarIconStateTests`: 27 test đạt. Toàn bộ: 285 test / 24 suite đạt (258 cũ + 27 mới).
- `xcodegen generate` + `xcodebuild ... Debug build` (app và widget): BUILD SUCCEEDED. Derived data đã xóa.
- Lỗi gặp khi làm: `Double.random(in:using:)` với generator hằng số lặp vô hạn, nên `IdleBlinkSchedule` tự tính từ `next()`.

## Chưa kiểm tra tay (để lượt MacBook cuối)
Bản /Applications/OSWidget.app của người dùng đang chạy, nên không mở thêm bản debug thứ hai (trùng bundle id, trùng icon và đồng bộ). Cần làm khi cài bản mới:
- Xem từng trạng thái: đăng một item (new chạy 3 lần rồi về unread), bật quiet, rút mạng, đặt token sai; mỗi trạng thái chạy một lần rồi nghỉ. Bật Reduce Motion: không animation. Xem icon ở thanh menu sáng và tối, và ở Retina.
- CPU: `top -pid <pid> -l 10` (hoặc Activity Monitor) sau mỗi lần đổi trạng thái; CPU phải về mức nghỉ sau tối đa 2 s. Idle chớp mỗi 2–3 phút một lần 0,3 s.
- Hình vẽ (nhất là chấm badge, vẫy tay, hướng quay của vẫy tay và nghiêng đầu) mới được xác minh qua build, chưa nhìn bằng mắt.

## Lệch so với file phase
- Phase ghi "dashed outline"; thiết kế dùng vòng cung nét đứt phía trên đầu nên pose có `dashedArc`.
- Thêm `tilt` (cho cú lắc của attention) và `badgeLeading` (chấm đổi sang trái khi dấu "!" đang hiện, tránh chồng nhau).
- Lần hiển thị đầu tiên khi khởi động hiện pose nghỉ, không animation; chuyển new sang unread không phát lại.

## Câu hỏi còn mở
Không.
