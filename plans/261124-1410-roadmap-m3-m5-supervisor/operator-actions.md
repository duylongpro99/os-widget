# Operator actions
Steps only the operator can run. Reply in chat with the Reply: line of each one.

## A1 · DONE · 2026-11-30 09:28 · Kiểm bằng mắt widget "Probe" ngày 8 (thử nghiệm A)
Vì sao: phase 5 cần biết sau 8 ngày (WidgetProbe cài 2026-11-22) app còn mở được không và widget còn đọc được App Group không. Chỉ mắt người thấy được widget hiện gì. Kết quả này chọn cách cài app cho phase 6.

Các bước:
1. Bấm icon Probe trên thanh menu (WidgetProbe đang chạy, PID 50087). Nếu không thấy icon, chạy:
   ```
   open /Applications/WidgetProbe.app
   ```
   và ghi lại app có mở được không (có thông báo lỗi nào không).
2. Trong menu Probe, bấm "Ghi dữ liệu".
3. Nhìn widget "Probe" trên desktop trong khoảng 10 giây: nó hiện mốc thời gian vừa ghi, hay hiện "App Group: lỗi", hay không đổi?
4. Nhìn widget OSWidget: vẫn hiện các thẻ mới (bài blog, Hermes) không?

Check: trả lời trong chat theo mẫu "A1 done: Probe mở được / widget hiện <mốc thời gian | App Group: lỗi | không đổi> / OSWidget widget <có | không> thẻ mới".
Rollback: none needed, chỉ xem và bấm "Ghi dữ liệu" (ghi một mốc thời gian vào file riêng của app thử nghiệm).
Reply: A1 done (or say what failed)
Done: 2026-11-30 10:31 A1 done

## A2 · DONE · 2026-11-30 11:44 · Đăng xuất rồi đăng nhập lại macOS: OSWidget tự chạy (checklist 10 của phase 5)
Vì sao: phase 5 còn đúng một mục mở: sau khi đăng nhập, OSWidget phải tự chạy (đăng ký chạy khi đăng nhập), có icon trên thanh menu, không có icon Dock, và đồng bộ lần đầu. Đăng xuất đóng mọi terminal, kể cả phiên giám sát này, nên chỉ bạn làm được và cần khởi động lại giám sát sau đó.

Các bước:
1. Lưu công việc đang mở. Ghi lại giờ đăng xuất (HH:MM).
2. Menu Apple → "Đăng xuất…" (Log Out), xác nhận. Không bỏ chọn gì thêm.
3. Đăng nhập lại. Không mở OSWidget bằng tay.
4. Trong khoảng 1 phút, nhìn thanh menu: có icon OSWidget không? Dock có icon OSWidget không (mong đợi: không)? Widget OSWidget trên desktop còn hiện thẻ không?
5. Mở Herdr, mở một phiên Claude Code trong thư mục os-widget, rồi gõ đúng dòng sau để giám sát chạy tiếp:
   ```
   cd /Users/onedayin20902/personal/os-widget && claude --dangerously-skip-permissions
   ```
   rồi trong Claude gõ:
   ```
   /loop /roadmap-supervisor tiếp tục giám sát roadmap @docs/roadmap.md
   ```
6. Trong phiên mới, gửi câu trả lời theo mẫu ở dòng Check. Giám sát viên sẽ mở một session đọc log `login` và vòng sync đầu, rồi đóng phase 5.

Check: trả lời "A2 done: đăng xuất HH:MM / icon thanh menu <có|không> / icon Dock <có|không> / widget <có|không> thẻ". Giám sát viên tự kiểm thêm: process OSWidget có PID mới, lsappinfo không có Dock, log category login và sync.status state=ok sau giờ đăng nhập.
Rollback: none needed, đăng xuất không đổi dữ liệu hay cài đặt. Nếu OSWidget không tự chạy, mở bằng `open /Applications/OSWidget.app` và báo lại, đó là lỗi cần sửa.
Reply: A2 done (or say what failed)
Done: 2026-11-30 13:23 cứ approve lần kiểm này quà cho qua (operator 2026-11-30 13:23; không đăng xuất, operator chấp nhận checklist 10 mà không kiểm)

## A3 · DONE · 2026-11-30 13:42 · Cài bản OSWidget có sửa cửa sổ Cài đặt (main b4eee77) vào /Applications
Vì sao: bản sửa (cửa sổ Cài đặt nổi lên trên cùng) đã review và merge vào main b4eee77, bản Release đã build và ký tự động (Team 22LZWPB3XL). Hook scout-block của repo chặn các session chạy lệnh có đường dẫn chứa "Build", nên bước chép vào /Applications phải do bạn chạy. Phase 11 nghiệm thu trên bản này (D51: A).

Các bước:
1. Mở Terminal (ngoài Claude) và chạy nguyên khối sau. Khối này kiểm chữ ký trước, chỉ cài khi chữ ký đạt, rồi kiểm lại sau khi cài:
   ```
   app=/var/folders/0n/9rp1_nfn2yv4stdvyz6tzx_r0000gn/T/tmp.zRe5M9Fw8h/Build/Products/Release/OSWidget.app
   if codesign --verify --deep --strict "$app"; then
     echo "chu ky ban build: ok"
     osascript -e 'quit app "OSWidget"' 2>/dev/null
     sleep 2
     rm -rf /Applications/OSWidget.app && ditto "$app" /Applications/OSWidget.app && open /Applications/OSWidget.app && date "+cai luc %H:%M:%S"
     codesign --verify --deep --strict /Applications/OSWidget.app && echo "chu ky ban cai: ok"
     pluginkit -m -v -i local.oswidget.app.widget
   else
     echo "chu ky ban build: LOI, khong cai"
   fi
   ```
2. Gửi lại trong chat các dòng nó in ra (không có gì bí mật trong đó).
3. Không cần xoá thư mục tạm: session review sẽ xoá và gỡ widget trùng nếu pluginkit liệt kê hơn một bản.

Check: trả lời "A3 done" kèm các dòng in ra: "chu ky ban build: ok", "cai luc HH:MM:SS", "chu ky ban cai: ok", và dòng pluginkit trỏ tới /Applications/OSWidget.app/Contents/PlugIns/OSWidgetWidget.appex. Giám sát viên kiểm thêm PID mới của OSWidget.
Rollback: nếu app mới không mở được, cài lại bản trước theo docs/setup-guide.md mục "Build và cài" từ commit 59e51cc (bản trước merge), hoặc báo giám sát viên để mở session build lại.
Reply: A3 done (or say what failed)
Done: 2026-11-30 13:43 chu ky ban build: ok / cai luc 13:43:33 / chu ky ban cai: ok / local.oswidget.app.widget(0.1) ... /Applications/OSWidget.app/Contents/PlugIns/OSWidgetWidget.appex (1 plug-in)
