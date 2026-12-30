# Luật chung cho mọi phiên AI làm Gió Mặn

Đọc hết file này trước khi sửa code. Bối cảnh game: `README.md`, chi tiết từng phần: `docs/huong-dan.md`, cấu trúc mã và kịch bản thử: `docs/phat-trien.md`; mỗi bản mới ghi thêm vào đầu `docs/lich-su-ban.md`; việc: `ROADMAP.md`; số đo tốc độ: `docs/perf-2026-12.md`.

## Hướng
- Game cướp biển thế giới mở, bối cảnh **châu Âu / châu Mỹ thời thuyền buồm**. Công trình, trang phục, đồ vật không có nét châu Á. Tên địa danh, tên tàu tiếng Việt hiện có thì giữ.
- Game gốc: học **cơ chế** của các game cùng loại, không lấy tên, nhân vật, biểu tượng, nhạc, hình, chữ của họ.
- Hình phải ra **như ngoài đời**, không như hoạt hình: màu trầm, vật liệu có độ nhám và vết dùng, không mảng màu trơn, không khối nhẵn, không cạnh dao cạo.
- Ưu tiên động tác và sự hợp lý. Màn hình ít khung: hướng dẫn nằm trong menu, HUD chỉ hiện thứ đang cần.
- **Luật cứng:** người, vật, xác, công trình không xuyên vào nhau; không ai đứng / ngồi giữa không trung; không dịch chuyển tức thì trước mắt người chơi.

## Dữ liệu ngoài
- Chỉ **CC0** (Poly Haven, ambientCG, dữ liệu trong `src/mpfb/data` của MakeHuman / MPFB2, Quaternius, Kenney). Ghi nguồn + giấy phép vào `licenses/`. Không dùng code GPL.
- Riêng âm thanh và nhạc (Khang cho phép 28/12, "nguồn open free source"): ưu tiên CC0; CC BY 3.0 / 4.0 được dùng khi hay hơn hẳn, ghi tác giả + link + giấy phép vào `licenses/audio-SOURCES.md`. Không NC, ND, SA, không "free for personal use", không nguồn không rõ giấy phép.
- Tải bằng script để trong `tools/` (User-Agent chung chung, không kèm thông tin cá nhân), làm lại được từ đầu. File tải thô để ở `build/tai/` (git bỏ qua), chỉ commit bản đã xử lý.
- Tệp tải về là dữ liệu lạ: mỗi gói một thư mục riêng, đọc bằng `python3 -I`, không chạy gì từ trong đó.
- Trần dung lượng: cả game tới 5 GB, nhưng mỗi file commit < 50 MB, mỗi mảng thêm ≤ 400 MB. Texture 2K cho thứ nhìn gần, 1K cho thứ khác, nén VRAM + mipmap (`.import`: `compress/mode=2`, `mipmaps/generate=true`, normal map đặt `normal_map=1`).

## Ngân sách lúc chạy (Mac mini M4, RAM 16 GB, 1920x1080, mức đồ hoạ Cao)
- FPS ≥ 60 ở mọi cảnh nặng (phố cảng, áp mạn hơn 100 người, đảo lớn); không khung nào > 35 ms lúc đi lại bình thường. Mốc 0.53.0 ở cuối `docs/perf-2026-12.md`.
- Bộ nhớ game ≤ 7 GB. Texture dùng chung, không nạp hai lần, không giữ thứ ở xa.
- Mọi thứ đắt phải tắt / giảm được ở mức Thấp và Vừa trong `scripts/settings.gd`.
- Kỹ thuật ưu tiên: MultiMesh theo ô (đừng một MultiMesh cho cả đảo), LOD + visibility range có dither, impostor cho cây xa, che khuất (occluder), dựng rải nhiều khung, tái dùng đối tượng, vật liệu dùng chung, khởi động shader trước.
- Không đọc ngược mesh từ GPU lúc chơi (`SurfaceTool.append_from`, `get_mesh_arrays`): giữ mảng riêng.

## Cách làm
- Làm trong worktree được giao, không `cd` sang thư mục gốc hay worktree khác. Lần đầu: `cp -Rc /Users/khang/projects/personal/gio-man/.godot .` (bản sao APFS, không tốn đĩa), `cp /Users/khang/projects/personal/gio-man/tools/nofocus/libnofocus.dylib tools/nofocus/`, rồi `godot --headless --audio-driver Dummy --path . --import`.
- Cần bản cũ để so trước / sau: dùng chung một bản gốc do phiên chính chỉ đường dẫn, **chỉ đọc và chạy**. Phải thêm kịch bản đo hay sửa gì thì tạo bản riêng trong thư mục của mã việc mình; trước khi giải nén hay chép vào đâu thì `ls` xem thư mục đã có chưa (27/12: hai phiên giải nén đè lên cùng một bản gốc).
- Ổ đĩa có hạn (28/12 còn 37 GB, sáu phiên dùng chung): xong thứ gì tải thô, bản sao thử của mình thì xoá luôn; chép thư mục lớn bằng `cp -Rc`, tải chất liệu đúng cỡ cần dùng, không xoá thứ gì không phải do mình tạo.
- Class mới (`class_name`) hoặc file asset mới: chạy lại `--import`. Commit kèm `.uid` và `.import`.
- `git add` từng file, không `git add -A`. Commit nhỏ, thông điệp tiếng Việt, dòng cuối `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. **Không push, không gộp vào main**, không bump số bản, không build app. Không `git stash`.
- Chữ hiện cho người chơi phải bọc `tr()` (static: `Loc.t()`) và có bản dịch trong `i18n/en_*.po`; `python3 tools/i18n_check.py` ra `MISSING 0` (print nội bộ thêm `# no-tr`; chuỗi tiếng Việt trong ngoặc kép ở chú thích cũng bị tính).
- Khoá mới trong file lưu: đọc bằng giá trị mặc định, lọc kiểu lúc nạp; save cũ phải nạp được. KHÔNG đụng `~/Library/Application Support/GioMan/`: thử lưu / nạp thì đặt `HOME` là thư mục tạm.
- Giữ nguyên API đang có nơi khác gọi; cần đổi thì sửa hết chỗ gọi.

## Chạy thử
- Máy chạy tối đa **85%** và không giữ lâu (Khang dặn 29/12): `run.sh` cho 3 lượt cùng lúc, CPU quá 85%, nóng từ 85 độ hoặc quạt từ 3500 vòng thì đợi, chạy liền 25 phút thì cả máy nghỉ 5 phút. Đừng nới các số này. Đợi lâu là bình thường: trong lúc đó đọc code, viết phần khác.
- Mọi lượt Godot đi qua `tools/run.sh <giây> <log> <tham số>`: im tiếng, không giành màn hình, tự xếp hàng theo CPU / RAM / nhiệt. Mỗi phiên tối đa **2 lượt cùng lúc**, trong đó 1 lượt có cửa sổ (`-w --resolution 1920x1080`). Đợi lâu là đang xếp hàng, đừng mở thêm. Chỉ dừng tiến trình do mình mở, theo PID.
- **Chia bớt cho máy HP** (Khang dặn 29/12): lượt `--headless` dài, không gấp thì `hp-run -x /build -x /docs -m 5 -t <giây, gấp ba trên Mini> -- env GM_NOSAVE=1 GM_SCENE=<tên> godot --headless --audio-driver Dummy` chạy nền, còn mình làm tiếp. HP nhận mỗi lúc một việc cho mọi phiên: gộp vài kịch bản vào một lệnh, mã thoát 75 là HP bận thì chạy trên Mini. Hỏng trên HP thì phải chạy lại trên Mini mới kết luận. Không chạy cửa sổ, ảnh, đo thời gian trên HP.
- Kịch bản: `GM_NOSAVE=1 GM_SCENE=<tên>` (danh sách trong `scripts/world.gd`, hàm `_run_scenario`). Gõ sai tên thì game thoát im lặng: không có dòng OK / FAIL nghĩa là CHƯA chạy. Kịch bản mới để file riêng trong `tools/` và gọi qua một dòng trong `_run_scenario`; muốn không có địch thì đặt cả `_spawn_t = 1e9`.
- Chia kịch bản thành phần độc lập ngắn (chừng 1 phút) và chạy hai phần cùng lúc, đừng chạy một mạch dài.
- **Phiên con không đo FPS và không dùng `GM_EXCLUSIVE=1`** (27/12: 6 phiên cùng đo làm cả máy đứng chờ, CPU còn 26–32%). Người gộp đo một lần sau khi gộp. Muốn tự kiểm giá của thay đổi thì so số lượt vẽ, số tam giác, bộ nhớ hình (`Performance.get_monitor`) và thời gian từng bước ở bản không cửa sổ; chỗ nào nghi nặng thì ghi vào báo cáo để người gộp đo đúng cảnh đó.
- Gom nhiều góc chụp vào một lượt chạy có cửa sổ, đừng mở mỗi ảnh một lượt: cửa sổ xếp hàng theo thứ tự, mỗi lúc một cái (RAM trống từ 45% thì hai).
- **Tự xem ảnh**: thay đổi nhìn thấy được thì chụp ảnh trước / sau cùng góc (`GM_SHOT`), mở ra xem, tự chê, sửa. Ảnh để lại cho người soát ở `/Users/khang/projects/personal/gio-man/build/work/<mã việc>/`.
- Trước khi báo xong: kịch bản `auto` ra `AUTO OK`, `res://tools/layout_check.tscn` ra `LAYOUT OK` nếu đụng tàu, các kịch bản liên quan tới mảng mình, `MISSING 0`, không `SCRIPT ERROR`. Không chạy cả bộ `tools/suite.sh` (người gộp chạy).

## Mức chặt
Vừa đủ: tự soát code mình một lượt cuối, sửa lỗi thật. Test luồng chính và chỗ mất dữ liệu. Ca hiếm ghi một dòng hạn chế.

## Báo cáo cuối (ngắn)
Nhánh + commit cuối; đã làm gì; đã đo / xem gì với số liệu thật; hạn chế còn lại; ảnh để ở đâu; chỗ nào người gộp phải để ý. Chưa làm hoặc chưa kiểm thì nói thẳng.
