# Lộ trình Gió Mặn

Chủ dự án muốn AI làm liên tục, tự chuyển sang việc kế tiếp. Mỗi phiên: đọc file này, làm mục **đầu tiên chưa xong**, kiểm chứng (kịch bản `GM_SCENE=auto` in `AUTO OK`, ảnh chụp từng cảnh mới), build `tools/build_app.sh install`, commit (chỉ `git add` đúng file của việc đó) + push, rồi đánh dấu `[x]` ở đây trong cùng commit.

Nguyên tắc: game gốc (không dùng tên / nhân vật / asset của AC hay The Pirate); asset bên ngoài chỉ CC0, ghi vào `licenses/`; ưu tiên tài nguyên miễn phí có sẵn hơn tự dựng; tiếng Việt trong game.

## Giai đoạn A — khắc phục điểm yếu (đang làm)
- [x] Leo trèo tự do, lên / sang tàu bằng động tác (0.4)
- [x] Đu dây khi áp mạn, chạy lên tường, nhảy xa, leo mũi / đuôi tàu, ngắm pháo bằng tay
- [x] Ghép việc của 4 agent: phong cách hình ảnh, sinh vật biển, nhiệm vụ + ngày đêm, ngắm súng khi chạy → kiểm thử, build, commit 0.5

## Giai đoạn B — mở rộng bản đồ và tài nguyên
- [x] Bản đồ lớn gấp đôi (bán kính ~5 km), 16 đảo: thêm 2 cảng mới, đảo rừng rậm có phế tích, đảo núi lửa có dung nham phát sáng, đảo pháo đài, bãi đá ngầm, đảo nhỏ có hang
- [x] Pháo đài trên biển: bắn sập tháp pháo từ tàu rồi đổ bộ hạ chỉ huy để chiếm; chiếm xong thành điểm an toàn, mở hợp đồng mới
- [x] Thời tiết: mưa, giông bão (sóng lớn, gió mạnh, tầm nhìn thấp), sương mù sáng sớm
- [x] Thêm loại tàu địch (tàu chiến lớn, tàu tuần tra nhanh, đội tàu hộ tống) và thêm thuyền mua được (2–3 chiếc)
- [x] Tài nguyên: gỗ, sắt, vải, đường, rum — lấy khi cướp / chiếm tàu, nhặt ở trại; giá bán khác nhau theo cảng
- [x] Nâng cấp tàu bằng tài nguyên: giáp thân, pháo mạn, tốc độ nạp, buồm (tốc độ), kho chứa, súng bắn đuổi, pháo cối, mũi húc
- [x] Nâng cấp nhân vật: máu, súng 2 nòng, ống nhòm, đồ lặn (hơi thở lâu hơn); mua ở cảng

## Giai đoạn C — tính năng
- [x] Màn hình bắt đầu (tiếp tục / chơi mới / cài đặt), menu cài đặt (độ nhạy chuột, âm lượng, chất lượng đồ hoạ)
- [x] Nhiều ô lưu
- [x] Mức truy nã: đánh tàu buôn / lính cảng thì truy nã tăng, tàu săn đuổi; hối lộ / chờ để giảm
- [x] Đi nhanh giữa các cảng đã ghé (có cảnh chuyển)
- [x] Đám đông ở thị trấn (người đi lại, ngồi quán, chợ), lính tuần trong cảng
- [x] Săn cá lớn bằng xuồng và lao móc (cá mập trắng, cá đuối)
- [x] Thêm nhạc / âm thanh môi trường (thị trấn, rừng, bão), hát của thuỷ thủ khi đi biển
- [x] Hiệu năng (đợt 1): ẩn chi tiết đảo xa theo cỡ vật, bản đồ nhỏ vẽ 15 lần/giây, khung nhiệm vụ không dựng lại mỗi khung, gộp mesh đầu nhân vật, dừng animation người > 80 m / ẩn > 220 m; kịch bản đo `GM_SCENE=perf|perf2|perf3`
- [x] Hiệu năng (đợt 2): đo 29/11 ở 1920×1080 với đồ hoạ 0.14+: thị trấn đông 76–81 FPS, áp mạn hai Long Vương 83–90 FPS

## Giai đoạn D — đánh bóng
- [x] Rà lại toàn bộ điều khiển và lời nhắc, sửa chỗ khó hiểu
- [x] README, ảnh chụp màn hình trong repo
- [x] Bản phát hành trên GitHub: v0.7.0 đăng ngày 29/11. Gói dựng bằng `ditto -c -k --keepParent build/GioMan.app build/GioMan-<bản>-macos.zip`; bản sau cũng chờ Khang đồng ý mới đăng

## Giai đoạn E — tàu chân thật (Khang đặt hàng 29/11; khoang phải có công dụng)
- [x] Đợt 1: đi bộ cầu thang xuống từng tầng, số tầng và khoang theo cỡ tàu, thân to hơn (0.8; plan ở `docs/superpowers/plans/`)
- [x] Đợt 2.0: nhẹ máy khi đông người (đo 29/11: 64 đấu 64 vẫn 65 FPS toàn màn hình)
- [x] Đợt 2a: thuỷ thủ thật — danh sách trong save, vị trí, đi lại giữa các tầng, kéo buồm, giữ lái, thế chỗ, thuê ở cảng (0.9; thiết kế `docs/superpowers/specs/2026-11-29-thuy-thu-design.md`)
- [x] Đợt 2b: tổ pháo 2 người nạp từng khẩu, đạn giết người và hỏng pháo, người thế chỗ; tàu địch cũng có người thật (0.10)
- [x] Sinh hoạt trên tàu lúc biển yên, báo động thì về vị trí; đồ riêng từng người (0.11, Khang góp ý 29/11)
- [x] Đợt 2c: áp mạn chia nhóm (leo sang / bắn từ xa / bắn trên chòi), hai tàu gần nhau bắn súng qua lại (0.12)
- [x] Đợt 3: hư hại thân theo vùng (cháy, thủng), thuỷ thủ dập / bịt, kho thuốc súng cháy nổ (0.12)
- [x] Đợt 4: nhuệ khí, địch đầu hàng, ngẫu nhiên theo mình hoặc bị giam; bán / xử tù binh lấy tiền (0.12). Chưa làm: bếp hồi nhuệ khí (thuỷ thủ mình chưa có nhuệ khí)
Đợt 2–4 phải brainstorm và chốt thiết kế với Khang trước khi làm.

## Giai đoạn F — sống trên tàu và đồ hoạ (29/11)
- [x] Nhuệ khí thuỷ thủ mình + phát rượu ở bếp; giao lái theo điểm trên hải đồ; thuê người ở quán rượu (0.13; thiết kế `docs/superpowers/specs/2026-11-29-nhue-khi-lai-tu-dong-design.md`)
- [x] Đồ hoạ chi tiết, chân thật hơn (Khang yêu cầu 29/11): texture ảnh chụp CC0, bầu trời có mây, mặt biển, cây + thảm cỏ, thân tàu ướt / rêu (0.14)
- [x] Lái tàu có quán tính + góc nhìn rộng kiểu AC4; sửa cầm súng, thêm vũ khí; bản đồ tròn (Khang góp ý 29/11, 0.15). Chờ Khang chơi thử cảm giác lái
- [x] Cho robot chơi thử dài và sửa lỗi tìm được; đá ven bờ có vân thật (0.16)
## Giai đoạn G — chiến đấu và thuyền phó (Khang đặt 29/11; thiết kế `docs/superpowers/specs/2026-11-29-chien-dau-va-thuyen-pho-design.md`)
- [x] Chế độ chiến đấu (V) + chuông + khẩu lệnh hô; chỉ khi chiến đấu mới bắn pháo; thuỷ thủ +30%, bỏ tên (0.17)
- [x] Thuyền phó: 16 người có độ hiếm, mua / săn mảnh / nâng cấp, lái thay, hô lệnh (0.18)
- [x] Đo lại FPS cảnh đông (thêm 30% người): 30/11, bản 0.26, 1920×1080, máy còn đang bận việc nền mà vẫn đạt: thị trấn 76–77, áp mạn hai Long Vương (92 người) 67–79, giông có vòi rồng + sóng 109, căn cứ xây đủ 78–81 FPS. Đo lại: `GM_SCENE=fps GM_SHIP=long_vuong`

## Giai đoạn H — còn thiếu so với game cướp biển thế giới mở kiểu AC4 (Khang dặn 29/11: cứ làm tiếp)
Chỉ làm cơ chế; tên, nhân vật, cốt truyện, hình, nhạc đều của riêng game này. Làm từ trên xuống, mỗi mục một bản, các con số Claude tự chọn và ghi rõ ở README.
- [x] H1 Thao tác trận biển: nấp tránh đạn (giảm sát thương), ống nhòm soi tàu (hạng, máu, hàng), chọn chiến lợi phẩm sau khi chiếm (vá thân / lấy hàng / giảm truy nã)
- [x] H2 Đạn xích (làm chậm), đạn nặng (gần, đau), thùng thuốc nổ sau đuôi (0.20)
- [x] H2b Súng quay ở lan can (bắn tay vào tàu đang áp sát) (0.26)
- [x] H3 Hạm đội: chiếm tàu thì gửi về hạm đội, cử đi chuyến buôn / cướp lấy vàng và hàng theo giờ
- [x] H4 Chiến hạm huyền thoại: ba trùm, mỗi chiếc một lối đánh (0.22)
- [x] H5 Bản đồ kho báu: mảnh bản đồ, manh mối, đào ở đảo (0.23)
- [x] H6 Đảo căn cứ: quán, xưởng, lò đúc súng, bến hạm đội, ba cấp mỗi cái (0.24)
- [x] H7 Hiểm hoạ biển: vòi rồng, sóng độc trong giông (0.25)

## Giai đoạn J — quốc gia, phe phái, lục địa (Khang yêu cầu 30/11; thiết kế `docs/superpowers/specs/2026-11-30-quoc-gia-va-luc-dia-design.md`)
- [x] J1 Ba quốc gia + ba băng hải tặc, cờ và màu riêng, lãnh thổ tô màu trên hải đồ; tàu buôn / hải quân / hải tặc tự đánh nhau theo quan hệ
- [x] J2 Trên bờ nhiều công trình hơn (làng chài, hải đăng, bến, kho); đáy biển ven đảo có san hô, rong, đá, đàn cá
- [x] J3 Lục địa lớn ở tây nam (thế giới mở rộng, đảo cũ giữ nguyên): địa hình nạp theo vùng, thủ phủ cảng, đồn, làng

## Giai đoạn L — va chạm và vụ nổ (Khang yêu cầu 30/11: "không được đi xuyên vật thể" là luật tối thượng; L1, L2 làm ngay sau J1)
- [x] L1 Bơi / lặn không xuyên qua thân tàu (và mọi vật rắn); soát lại mọi chỗ người đi xuyên
- [x] L2 Tàu chìm theo phương thẳng đứng, không ngả đè lên tàu bên cạnh
- [x] L3 Gài thuốc nổ lên tàu địch (khi đang trên tàu nó): nổ dây chuyền trên boong rồi tàu chìm
- [x] L4 Vụ nổ thật hơn: cầu lửa, sóng xung kích lan trên mặt nước, mảnh vỡ, rung màn hình theo khoảng cách

## Giai đoạn K — tàu chi tiết và trận đánh thật hơn (Khang yêu cầu 30/11; làm ngay sau J1)
- [x] K1 Trúng đạn: mảnh gỗ văng ra thật (mảnh có hình, xoay, rơi xuống nước / boong), vết vỡ trên thân
- [x] K2 Bắn pháo: lửa phụt và chớp sáng ở miệng nòng, khói dày, nòng giật lùi
- [x] K3 Cabin thuyền trưởng dưới chỗ cầm lái: có cửa, đi vào được, bàn hải đồ, giường, rương (chỉ tàu có lầu lái cao ≥ 2 m: Bão Táp, Thần Phong, Hoàng Long, Long Vương)
- [x] K4 Lối xuống hầm có cửa: phải mở (F) mới xuống được; thuỷ thủ tự mở khi đi qua (cửa ở miệng hầm boong chính; cầu thang giữa các tầng dưới vẫn để trống)
- [x] K5 Tầng dưới: pháo đặt đúng sau từng lỗ pháo (hiện lỗ pháo tầng dưới trống trơn, không hợp lý)

## Giai đoạn I — cân bằng và lấp chỗ còn thiếu (Claude tự chọn 30/11 vì Khang dặn "cứ làm, đừng dừng"; Khang sửa thứ tự được)
- [x] I1 Cân bằng trùm bằng mô phỏng (`GM_SCENE=duel`, 30/11): trùm từng đứng ngoài tầm pháo nã cối / bắn tỉa (không thể thắng) → giờ đánh trong 150–255 m; hạ máu ~40%, sát thương ~15%. Kết quả: Thần Phong thua, Hoàng Long nâng cấp thắng Bạch Cốt, Long Vương nâng cấp + căn cứ thắng Bạch Cốt và Hỏa Long Đỏ, Sương Ma vẫn khó nhất
- [x] I2 Cân bằng kinh tế: đo vàng mỗi giờ của từng nguồn (cướp, hạm đội, căn cứ, kho báu, trùm, buôn), hãm nguồn nào làm giàu quá nhanh
- [x] I3 Trang trí tàu: màu buồm, sơn thân, cờ riêng; mua ở xưởng tàu
- [x] I4 Chai thư trôi dạt: sưu tầm mẩu chuyện gốc của vùng biển, đủ bộ được thưởng
- [x] I5 Săn thú trên đảo (lợn rừng, rắn…) lấy da / thịt để làm đồ và nấu ăn
- [x] I6 Đồ đạc trên đảo bớt khối (nhà, bến, rương, đá nhỏ)

## Chờ góp ý
- [ ] Đồ hoạ đợt 2 (chờ Khang góp ý): mô hình người (mặt, tóc, quần áo có nếp — cần bộ nhân vật CC0 khác), đồ đạc trên đảo bớt khối


## Giai đoạn N — ngôn ngữ (Khang yêu cầu 30/11 tối)
- [x] N1 Góc lái gần tàu hơn; bấm quá nấc buồm thì kéo góc nhìn lại gần (trước đây hiểu nhầm thành xa ra)
- [x] N2 Giọng hô khẩu lệnh tiếng Anh (Piper en_US-joe, CC0), chọn trong cài đặt: theo ngôn ngữ / Tiếng Việt / English
- [x] N3 Bộ ngôn ngữ tiếng Anh đầy đủ (chọn trong cài đặt), chữ gốc tiếng Việt = msgid, bản dịch ở `i18n/en_*.po`

## Giai đoạn M — tàu thật hơn, hư hỏng và sửa chữa (Khang yêu cầu 30/11 tối)
- [x] M1 Cửa hầm đúng kiểu tàu buồm: bỏ chòi mái dốc + cửa đứng; thay bằng gờ chắn nước (coaming) quanh miệng hầm và nắp sập có bản lề lật lên (theo tư liệu tàu chiến thế kỷ 18)
- [x] M2 Sửa lỗi đè hình (z-fighting) ở cửa khoang thuyền trưởng và bên trong khoang
- [x] M3 Khoang dưới giống thật hơn: võng thuỷ thủ, bàn ăn treo giữa các khẩu pháo, bếp lò, cột trụ, xà ngang có khuỷu, thùng nước, hộp đạn, đèn treo, tời neo
- [x] M4 Vá thân tàu: máu thân dưới 40% thì thuỷ thủ đi vá dần, tối đa về 40%, tốn Gỗ + Sắt trong kho; hết vật liệu thì không vá được
- [x] M5 Buồm rách khi giao chiến (đạn xích rách nhiều hơn): tàu chậm theo mức rách; thuỷ thủ vá buồm bằng Vải; buồm hiện vết rách
- [x] M6 Pháo bị bắn hỏng: mất ô bắn đó (mạn đó bắn ít phát hơn), có hình pháo hỏng (nòng lệch, bệ vỡ, cháy đen); sửa ở cảng (xưởng tàu) hoặc thuỷ thủ sửa bằng Sắt khi yên

## Giai đoạn O — thế giới rộng hơn và đồ hoạ chân thật (Khang yêu cầu 30/11 khuya: làm sau khi xong M và N; "đồ hoạ hiện tại như con nít, làm chân thật hơn"). O1–O3 xong ở 0.31 (14/12: phiên 1/12 bị ngắt, cứu lại từ worktree, gộp, kiểm đủ bộ kịch bản)
- [x] O1 Bản đồ to ra: nới bán kính thế giới, thêm vùng biển + đảo mới (giữ đảo cũ), hải đồ/minimap theo kịp, hiệu năng nạp theo vùng
- [x] O2 Lục địa có nhiều thành phố và làng mạc (mỗi nơi bố cục riêng: chợ, nhà thờ/đình, pháo đài, bến, ruộng, đường nối), đường đi bộ giữa các nơi
- [x] O3 Công trình cổ để khám phá: phế tích đền, tháp canh đổ, hang động, mộ cổ, xác tàu mắc cạn — có đồ / manh mối / câu đố nhỏ, ghi trên hải đồ khi phát hiện
- [x] O4 Đồ hoạ chân thật (xong qua O4a–g; còn nhà nguyện Vọng Hải chờ Khang): vật liệu PBR (texture CC0 Poly Haven / ambientCG) cho gỗ tàu, đá, mái, đất; ánh sáng (GI/SDFGI hoặc LightmapGI tuỳ hiệu năng, sương nhẹ, tone mapping ACES), nước biển (bọt, khúc xạ), cây cối mật độ cao; giữ ≥ 60 FPS 1080p
- [x] O5 (0.33) Mô hình người chân thật hơn (bộ nhân vật CC0 chi tiết hơn) — trước là "Đồ hoạ đợt 2". Ứng viên: Quaternius Universal Base Characters (CC0, cùng bộ xương UAL đang dùng)

O4 chia nhỏ (Claude tự chia 14/12; mỗi phần ảnh trước / sau `GM_SCENE=gfx` + FPS đo xen kẽ 2 lần, tắt vsync khi đo):
- [x] O4a Ánh sáng: tone mapping, sương theo độ cao, SSAO / SSIL, thử SDFGI
- [x] O4b Vật liệu PBR CC0 cho nhà: tường vôi, gạch, mái ngói, gỗ, đất đường, đá lát
- [x] O4c Kiến trúc từng nơi: lò rồng / lò tròn thật ở Lò Gốm, chùa hai tầng mái cong, đình, gác chuông Vọng Hải; quảng trường Kim Sa và Vọng Hải khác nhau (hiện dùng chung lõi cảng)
- [x] O4d Biển: bọt theo đỉnh sóng, vệt nước sau đuôi tàu, nước ven bờ trong hơn
- [x] O4f (0.36; còn lại: nhà nguyện châu Âu ở Vọng Hải — để Khang chốt phong cách) Còn yếu sau O4 (14/12): ~~luống chè như ống cụt~~ (xong 14/12: shader lá `shaders/tea_bush.gdshader` + luống chia đốt 0,8 m); ~~đống củi xám như đá~~ (xong 15/12: vỏ nâu + mặt chẻ); nhà nguyện châu Âu cạnh tháp chuông mái cong ở Vọng Hải; ~~hoàng hôn nước lốm đốm nâu tím~~ (xong 15/12: phẳng bớt pháp tuyến tia phản chiếu khi mặt trời thấp); ~~đêm mặt biển quá tối~~ (xong 15/12: biển lấy trăng làm nguồn sáng, vệt trăng, ánh trời đêm); ~~bọt sát mạn to, đốm da báo~~ (xong 15/12: dải hẹp đổi bề rộng theo nhiễu, ren nhỏ); ~~đường đất lục địa chưa có vật liệu ảnh chụp~~ (xong 15/12: lớp đất thứ 4 trong terrain_material, trọng số = 1 - alpha màu đỉnh)
- [x] O4e (0.34, 15/12: game nghẽn GPU chứ không phải CPU — `cpu_process` cũ chỉ là mẫu 1 khung; thủ phạm là MSAA 4x. Thêm "Khử răng cưa: MetalFX" mặc định = dựng 85% + MetalFX temporal: thị trấn 1080p 62 -> 78, áp mạn 64 -> 73, căn cứ 76 -> 97. Kịch bản fps giờ lấy trung bình mọi khung) Hiệu năng sau O4 (đo 14/12, 1080p, tắt vsync: thị trấn ~61, áp mạn 56–65, giông 91, căn cứ 73; 0.31 là 70–84): biển đọc ảnh màn hình mỗi khung (khúc xạ), áp mạn thêm ~1 triệu tam giác, cpu_process 15–19 ms (0.31: 12–14). Cây cối dày hơn, có LOD / impostor để giữ FPS; số node từ 0.31 đã 25k (0.30: 15k), xem lại dựng sẵn thành phố / phế tích ở xa
- [x] O4g (0.39: lượt rải thêm cụm rừng + bụi dưới tán + nhóm cọ dọc bờ trên đảo biển, không đụng lục địa; cây xa dùng model thô sẵn có. FPS thị trấn ~80→76, căn cứ ~95→90, áp mạn / giông không đổi. Áp mạn 98 người ~75 FPS ≥ 60 nên chưa cần cắt bóng / xương) Cây cối dày hơn có LOD / impostor (phần còn lại của O4e cũ); áp mạn 98 người còn ~73 FPS — xem bóng đổ của người / số xương.

## Giai đoạn Q — cốt truyện hồi 2 (Claude tự đề 14/12: cốt truyện mới 6 bước, chưa đi qua thế giới mới)
- [x] Q1 (0.33, hồi 2 "Người Sóng Đá", bước 7–14) 6–8 bước nối tiếp "Tấm hải đồ rách": qua lục địa, 2–3 công trình cổ, cảng mới, trùm cuối; nội dung gốc, có bản tiếng Anh
- [x] O5b (0.37: scripts/human_cloth.gd dời đỉnh thân ra dáng vải rộng ở tư thế nghỉ; nón lá có nan + quai. Còn: nam cơ bắp mặc áo rộng hơi như thùng phuy, miệng tay áo như chun; shaders/human_head.gdshader không còn dùng — chờ Khang cho xoá) Quần áo người còn bó sát như đồ legging (shader trên da): thêm lớp vải rộng (áo dài tay phồng, quần ống rộng, váy / áo dài cho nữ) bằng mesh riêng hoặc phồng đỉnh theo xương; nón lá cần vân lá; giày mũi nhọn.
- [x] Q2 (22/12 Khang giao tự quyết: giữ như đang làm) Sương Ma đã bị hạ trước hồi 2 thì bước 13 cho hiện lại để đánh (đang làm vậy, không thưởng trùm lần hai) hay tính xong ngay?

## Giai đoạn R — robot chơi thử dài và sửa lỗi
- [x] R1 Sửa kịch bản `swivel` — 14/12: lỗi game thật — `swivel_near()` lấy súng ĐẦU TIÊN trong 1,6 m chứ không phải gần nhất, trên tàu nhỏ bấm F vào nhầm súng mạn bên kia. `sailtear` / `charge` chập chờn khi máy bận: sailtear tắt sinh địch, charge kiểm ngay sau vụ nổ.
- [x] R2 Robot chơi dài trên thế giới 0.31 (đi qua thành phố mới, phế tích, đường đất), sửa lỗi tìm được — 15/12: `GM_SCENE=playtest` (`tools/playtest.gd`, ~40 phút game, có lưu / nạp thật). Lỗi game đã sửa: tàu lớn rời cầu tàu bẻ lái sớm, đuôi quét vào đầu cầu đứng ì ~40 giây; thang mạn thả ngay chân dây cột buồm nên đứng đầu thang không xuống được; lời nhắc "Nói chuyện với phó" che "Cầm lái"; nhân vật kẹt cứng mãi khi chạy / nhảy sát luống chè Đồi Chè; lợn rừng húc chết người đang leo thang tháp cao 5-9 m; dân đi dạo lọt vào trong nhà / chân tháp chuông nên không tới gần nói chuyện được; trùm (Hỏa Long Đỏ) tự trúng thùng thuốc nổ của mình rồi chìm thì không ai được tính công (không ghi đã hạ, không thưởng).
- [x] R3 (0.41, 22/12 Khang giao tự quyết: thu hẹp vòng xuất hiện của Bạch Cốt; chừa lối giữa các luống chè; nhà nguyện Vọng Hải giữ nguyên):
  - Tháp Mỏm Đá (đích bước 9 cốt truyện, ~(-4516, 2057)) nằm trong vòng 1500 m quanh hang Bạch Cốt (-3900, 3200) và gần súng đồn Ghềnh Đá: 2 trên 3 lần chạy đủ, tàu Bão Táp chìm trên đường tới tháp (robot không đánh trả nên nặng hơn người chơi thật). Thử: `GM_PT_LEGS=start,scout,act2,to_kim_sa,kim_sa,road_salt,reload,to_vong_hai,road_pottery,tower_ruin`. Dời hang / thu hẹp vòng / để vậy cho khó?
  - Luống chè Đồi Chè (hộp cao 0,75 m, ~25 luống quanh làng từ 50 tới 100 m) không bước qua được và cũng không đu qua được (tia tìm mép đu bắt đầu ở 0,9 m), chỉ qua được bằng cách vừa chạy vừa nhảy; ra khỏi làng ngoài đường đất (vd tới Vòng Đá Ba Gió) rất khó. Thử: `GM_PT_PROBE="-2553,5106,-2531,4852" GM_PT_LEGS=none` (thêm `GM_PT_PROBE_SPRINT=1` để giữ Shift). Hạ luống / cho đu qua vật thấp / chừa lối?
  - Chưa tái hiện lại được (mỗi thứ gặp 1 lần trong 4 lần chạy đủ, robot đã in thêm chi tiết): hải trình từ Bãi săn Khói Xa tới Xác tàu Ngọc Trai tự huỷ liên tục ở (-2207, 3477); ngủ trên tàu (`_sleep`) không nhảy giờ, không có thông báo nào.

## Giai đoạn S — Claude tự đề 15/12 (hết mục tự làm được; Q2, R3, nhà nguyện chờ Khang)
- [x] S1 (15/12: 90 kịch bản, 0 SCRIPT/SHADER ERROR, 0 FAIL, LAYOUT OK; course / duel / nations / playtest / soak hết giờ như thường) Chạy lại cả bộ kịch bản (`tools/suite.sh`) trên 0.39 — lần đủ gần nhất là 0.33, từ đó đã gộp O5b quần áo, R2 sửa 7 lỗi, O4g cây
- [x] S2 (15/12: chạy riêng 3 lần đều đúng; mọi nhánh đều có thông báo, chỉ nhánh game đang dừng lúc màn tối thì bộ đếm đứng theo time_scale = 0 → nay bỏ qua time_scale) Ngủ trên tàu (`_sleep`) có lúc không nhảy giờ, không thông báo (R2 gặp 1/4 lần): tìm nguyên nhân trong code
- [x] S3 (15/12: không tái hiện được — chạy từ đầu robot chọn bãi săn khác. Khả năng cao là `_threats_near(300)` quanh vùng hang Bạch Cốt: người lái bỏ hải trình kèm thông báo "Có địch gần!", đúng thiết kế; robot in mọi thông báo nên lần sau sẽ rõ) Hải trình tự huỷ liên tục ở (-2207, 3477) (Bãi săn Khói Xa → Xác tàu Ngọc Trai, R2 gặp 1/4 lần): tìm nguyên nhân
- [x] S4 (15/12: talk_to không nhích lại gần trong 1 giây thì đi chéo 75° sang một bên 1,2 giây, đổi bên mỗi lần) Robot playtest: tới nói chuyện mà vướng vật (đống muối) thì đi vòng thay vì báo BAD

## Giai đoạn T — lén lút sâu hơn (Claude tự đề 22/12: tham chiếu lén lút kiểu AC4 của Khang mà mới chỉ có cúi bụi + đâm lưng)
- [x] T1 (0.41) Lao từ trên cao (mái, tháp, vách; thấp hơn 2–12 m) xuống hạ lính chưa vào trận, hai tên đứng sát thì hạ cả hai, không mất máu vì rơi; có mái / tường che thì không được
- [x] T2 (0.41) Phím T huýt sáo dụ tên gần nhất (18 m); lính thấy xác đồng bọn thì chạy tới soát và gọi tên gần đó. Kịch bản `GM_SCENE=stealth` in `STEALTH OK`
- [x] T3 (0.43) Ống thổi tiêu: tiêu ngủ (40 giây, bị đánh là tỉnh) và tiêu phát cuồng (đánh đồng bọn 15 giây rồi gục); mua ở mục Vũ khí, có số lượng. Đầu lĩnh (máu ≥ 200) và xạ thủ trên chòi không trúng. Kịch bản `GM_SCENE=gadgets`
- [x] T4 (0.43) Đạn khói (che tầm nhìn, địch mất dấu) và dao ném. Phím 3 đổi, E dùng. Hạn chế: chưa có động tác ném riêng

## Giai đoạn W — động tác và logic chân thật (Khang đặt 23/12: chú ý động tác nhân vật, logic chân thật; khoan thêm nhiệm vụ / đồ)
- [x] W1 (0.44) Nhịp chân khớp tốc độ đi / chạy (hết trượt chân, cả dân và thuỷ thủ); ngắm mà đi lùi thì chân bước lùi; khiêng đồ đi chậm
- [x] W2 (0.44) Combo chém ba nhát, dáng đỡ kiếm riêng; lính đỡ được đòn (25%, đầu lĩnh 45%; nhát thứ ba không đỡ được), hai kiểu chém, sát thương rơi đúng lúc lưỡi tới
- [x] W3 (0.44) Sức nổ hất ngã rồi bò dậy (cả người chơi khi nổ sát), ngủ dậy lồm cồm, ném đồ có động tác và đồ rời tay đúng lúc. Kịch bản `GM_SCENE=motion`. Hạn chế: chưa xoay chân khi đi ngang; đang ngã vẫn bấm được F
- [x] W4 (0.44) Màn hình gọn: nhiệm vụ / vàng chỉ hiện vài giây khi đổi, bỏ giờ và chip điều khiển, bảng góc trái chỉ hiện thứ đang cần, tối đa 2 thông báo; menu Esc có Nhiệm vụ và Điều khiển; Cài đặt bật lại kiểu đầy đủ (Khang góp ý 23/12)

## Giai đoạn Y — đêm 23→24/12: làm tốt cái đã có, đúng vật lý, không thêm nhiệm vụ / đồ mới
- [x] Y1 (0.45, 24/12: cả bộ 113 kịch bản, LAYOUT OK; sửa 2 lỗi bộ bắt được: không đứng được pháo cạnh miệng hầm, lính bị chắn chạy tại chỗ) Soát X10, gộp, review một lượt, chạy cả bộ, phát hành 0.45.0
- [x] Y2 Menu và hướng dẫn khớp tính năng mới (phím 4 băng bó, F xuống hầm, gồng lao, thể lực, tàu nào săn được); mục nào nằm sai chỗ thì xếp lại
- [x] Y3 (24/12, 0.46: người ngả bù tối đa 7°. Hạn chế: xà buồm hai tàu áp mạn vẫn có thể cắt nhau) Vật lý trên boong khi giông: người nghiêng mình giữ thăng bằng thay vì nghiêng cứng theo sàn; đồ lỏng và cột buồm hai tàu sát nhau không xuyên nhau
- [x] Y4 Kinh tế khớp luật mới: tiền hợp đồng săn tàu theo cỡ tàu địch thật; econ_model theo vùng biển (ECON OK)
- [x] Y5 (24/12: mỗi đảo cảng thêm tối đa 4 người trên hai cánh phố; bến đã có va chạm từ X10; chữ hải đồ né biểu tượng; lính tuần không lún vào cột — noclip đảo tổng 0, AUTO OK) Đảo mới có sức sống: người đi lại ở phố mới; mép bến có va chạm; chữ trên hải đồ không đè nhau
- [x] Y6 (24/12: dựng đảo 10,7 -> 8,9 giây nhờ gộp mesh phố trên nhiều luồng; thêm màn "Đang dựng biển đảo…" khi bấm Chơi; bỏ logo Godot lúc mở) Mở game nhanh lại (13 giây -> gần 9)
- [x] Y7 Giông ban đêm vẫn nhìn rõ boong
- [x] Y8 (24/12, 0.46: rơi, bơi, lao xuống biển; bến / xuồng / đạn do kịch bản sẵn có kiểm. Hạn chế cố ý: đạn pháo không cộng vận tốc tàu bắn (cộng thì lệch ngắm)) Soát vật lý những gì đã có: rơi từ cao, bơi, lên xuống bến, đạn pháo, xuồng; sửa lỗi nhìn thấy được
- [x] Y9 Lỗi "triangulation failed" trong HUD bản đồ

## Giai đoạn X — Khang đặt tối 23/12 (chia subagent, mỗi mảng một nhánh)
- [x] X1 Máu tự hồi tối đa 40%, còn lại phải băng / uống thuốc / ăn / ngủ
- [x] X2 Vết thương trên người, mất máu càng nhiều càng nặng
- [x] X3 Nắp hầm luôn đóng; bấm F chuyển cảnh đi xuống / lên, bước chậm từng bậc, trong video không có nắp; góc máy đoạn phim gần, có bố cục
- [x] X4 Động tác cầm lái, bánh lái quay nhẹ / mạnh
- [x] X5 Đi được tới sát mũi và đuôi tàu
- [x] X6 Xuồng săn thật hơn; cá mập, cá voi; mở đầu săn bằng cảnh đứng mũi xuồng cầm lao (không thả xuồng); chỉ tàu đủ lớn mới săn; giữ chuột gồng lao, vòng ngắm thu nhỏ
- [x] X7 Thể lực (chạy, chém tốn sức); ngày tháng năm giả định từ 1716
- [x] X8 Đảo hình chữ nhật, bản đồ rộng thêm
- [x] X9 Áp mạn: địch không mạnh theo tàu mình; nhỏ sang lớn thì trèo, lớn sang nhỏ thì đu / nhảy; lính hai bên qua lại; trận >= 3 phút; tàu địch cháy rồi mới nổ; vụ nổ lan sát thương
- [x] X10 (soát lại 30/12 bằng `noclip`: đồ vật, dân trên 46 đảo 0 lỗi, sau khi dời hai chỗ đè nhau trên đảo mới. Hạn chế: trận áp mạn đông trên tàu lớn thỉnh thoảng người lấn nhau hoặc xác lấn đồ, `long_vuong` 19 lần trên 4986 mẫu, phần lớn dưới 13 cm, sâu nhất 37 cm) LUẬT CỨNG, soát sau khi gộp hết: không người / vật / xác nào xuyên qua nhau (đang đứng, đang đi, đang nằm, chết nằm xuống); đồ vật đặt trên tàu / đảo cũng không được đặt xuyên vào nhau (nhà, cây, đá, thùng, pháo, xuồng, thang, cột). Còn: người đôi lúc lấn nhau / giẫm qua xác ở chỗ chật; cột, xà hai tàu áp mạn có thể cắt nhau
- [x] X11 Biển động: sóng đánh tàu lắc cả bốn chiều (chúi mũi, nghiêng mạn, nhấc hạ, giật ngang), tàu nhỏ lắc mạnh hơn tàu lớn
- [x] X12 Bỏ hiệu ứng tiền bay khi chiếm tàu / nhặt vàng

## Giai đoạn U — lỗi và yêu cầu Khang báo khi chơi thử (22/12, ưu tiên trên T3)
- [x] U1 Nắp hầm mở kiểu lật lên (đang thấy mở ngang); đứng ở dưới mở được nắp để leo lên
- [x] U2 Người không đi xuyên qua nhau
- [x] U3 Nâng cấp tính riêng từng tàu (đang: nâng một chiếc thì mua chiếc khác cũng full)
- [x] U4 Địch thấy người chơi phải đuổi theo người chơi (đang chạy thẳng một hướng)
- [x] U5 Đứng trên cao / bám thân tàu lúc tàu áp vào tàu hay công trình khác thì không mất máu oan
- [x] U6 Lái tàu tới sát tàu địch mà chưa leo sang thì không bị phát hiện
- [x] U7 Rời bánh lái khi đang đánh: địch vẫn bắn, thuyền phó lái và bắn trả
- [x] U8 Người chơi tự nạp đạn và bắn phụ ở khẩu pháo
- [x] U9 Pháo cối nâng cấp xong phải thấy được trên tàu
- [x] U10 Nhuệ khí địch tụt khi mình đang trên tàu nó: có cảnh quay địch đầu hàng rồi mới hiện bảng chọn (tránh bấm nhầm lúc đang đánh)
- [x] U11 Cảnh quay cho từng lựa chọn sau khi chiếm: lấy hàng (khuân đồ về tàu mình), đốt lấy vàng, nhập hạm đội (đội mũ trao quyền cho một người)
- [x] U12 Lính bắn tỉa trên cột buồm
- [x] U13 Bỏ thanh máu trên đầu người (địch và thuỷ thủ)
- [x] U14 Thuỷ thủ tầng dưới kẹt đồ đạc lúc đổi mạn: kẹt thì tìm đường vòng (A* tại chỗ, `Crew.path_around`). Hạn chế: trên boong chính vẫn còn vài cú dời ở bậc boong lái (có từ trước)

## Giai đoạn V — nâng trải nghiệm (Khang yêu cầu 22/12)
- [x] V1 Hiệu ứng: trúng đòn, súng, đạn pháo xuống nước / vào gỗ, khói lửa, vệt tàu, nhặt vàng
- [x] V2 Hiển thị thông tin: HUD gọn, thông báo không che giữa màn hình, theo ngữ cảnh, la bàn / hướng mục tiêu
- [x] U15 Súng bắn đuổi (hai nòng ở mũi, đạn bay ra từ miệng nòng) và mũi húc (đai sắt, cấp 2 thêm mỏ sắt) có hình trên tàu (`scripts/upgrade_props.gd`)

## Giai đoạn Z — Khang góp ý sau khi chơi 0.46 (24/12)
- [x] Z1 (0.46.2) Đổ bộ bị giật: tìm đường vòng làm đứng hình vài giây (~11 → ~53 FPS, ~110 người, M4). Người sống đi xuyên qua xác được lúc đổ bộ (Khang chốt)
- [x] Z2 (0.47) Lính hai bên dai hơn, khó chết hơn; quân áp đảo làm địch tụt nhuệ khí và đầu hàng, không phải chờ đủ 3 phút / đủ các đợt
- [x] Z3 (0.47) Tàu địch đã chiếm không đếm giờ: lái ra xa một đoạn là nổ. Hạn chế: không lái đi thì nó cháy mãi
- [x] Z4 (0.47) Xuồng nằm trên giá giữa boong: thuyền chài không có, tàu nhỏ 4 chỗ, vừa 6, lớn 8, tàu rất lớn 2 chiếc. Hạn chế: chỗ chật người / xác đôi khi còn lấn mũi xuồng
- [x] Z5 (0.47) Đổ bộ lên bờ: hạ hết buồm, đứng yên gần bờ thì chèo xuồng vào (một mình / mang quân), thuỷ thủ đi theo, đánh cùng, có thể chết; chèo về; thuyền chài thì bơi. Hạn chế: người theo đi theo vết chân, mới thử kỹ ở Đảo Hoàng Hôn; thoát game lúc đang trên bờ thì về lại tàu
- [x] Z6 (0.47) Cảnh lấy hàng sau khi thắng: xếp đồ trên boong tàu mình, không khiêng từ tàu bên kia sang
- [x] Z7 (0.47.1) Cảnh đổ bộ đông nhẹ hơn: bước đi chỉ xét vật cản gần, đứng yên thì không ghi lại vị trí (~46 → ~51 FPS, ~110 người, M4)
- [x] Z8 (0.47.2) Đổ bộ đất liền (làng, đồn) đã thử; cảnh báo khi pháo đồn bắn tới tàu neo; người đi theo không cắt góc qua đá; hết sọc nước ở mép màn hình
- [x] Z9 (0.47.3) Tàu lớn chèo hai xuồng: xuồng thứ hai không còn đầy nước, mái chèo không đâm nhau, khung hình thấy cả hai. Hạn chế: lúc sinh hoạt đôi khi người lấn gờ hầm / chân cột 9–17 cm
- [x] Z10 (0.48) Vùng bản đồ hình chữ nhật (không phải đảo hình chữ nhật): đảo trở lại dáng tự nhiên, bến vẫn thẳng
- [x] Z11 (0.48) Băng Hải ở cực bắc: tuyết phủ trắng, mặt biển đóng băng đi bộ được (tính là đất liền)
- [x] Z12 (0.48) Hải đồ bớt rối: ẩn / hiện 9 lớp, mặc định ẩn đường bộ và lãnh hải
- [x] Z13 (0.48) Leo trèo đúng logic: chỉ chỗ có chỗ bám (thang mạn tàu, thang nhà, vách đá); bỏ đu lên đồ thấp. Hạn chế: thuỷ thủ máy sang tàu cao hơn chưa đi đúng thang; thang nhà chỉ có ở một phần số nhà

## Giai đoạn AA — Khang yêu cầu 25/12 (chia 4 mảng)

Đổ bộ (AA1–AA4)
- [x] AA1 Đổ bộ lên bờ được từ khoảng cách xa hơn (hiện phải áp rất sát bờ mới bấm được)
- [x] AA2 Chọn số người đổ bộ; một xuồng tối đa 7 người, từ người thứ 8 thì tàu lớn hạ 2 xuồng (tàu chỉ có 1 xuồng thì giới hạn theo sức chở)
- [x] AA3 Đi một mình: nhân vật tự chèo xuồng vào (và chèo về), không ngồi cho xuồng tự trôi
- [x] AA4 Ra lệnh cho thuỷ thủ trên bờ: đứng yên, tấn công khu vực chỉ định, tản ra chạy trốn, quay về xuồng, bảo vệ thuyền trưởng. Phím Y (scripts/crew_orders.gd). Hạn chế: đi thẳng tới chỗ chỉ định chỉ né vật tại chỗ, không tìm đường vòng quanh cả dãy nhà; khẩu lệnh mới chưa thu giọng

Người trên tàu (AA5–AA6)
- [x] AA5 Khu chữa bệnh: lính mất nhiều máu vào nằm, hồi dần theo thời gian
- [x] AA6 Pháo hỏng: Khang báo chưa sửa được — kiểm lại, sửa, và cho người chơi thấy vì sao chưa sửa

Trúng đạn và chìm (AA7–AA9)
- [x] AA7 Trúng đạn thì mảnh gỗ văng ra, có hiệu ứng
- [x] AA8 Tàu nổ: vật thể bắn lên không; tàu gãy đôi hoặc thủng lỗ lớn rồi mới chìm
- [x] AA9 Thùng nổ không tự nổ: chỉ nổ khi tàu địch cán vào hoặc mình bắn trúng

Cấu trúc tàu (AA10–AA13)
- [x] AA10 Bỏ nắp hầm; lính đi lên xuống thẳng; người chơi vẫn chuyển cảnh như cũ
- [x] AA11 Xà mũi (bowsprit) dài như tàu thật, chạy qua đầu người trên cột bitt, hai súng đuổi ở hai bên; vẫn đi tới đầu mũi
- [x] AA12 Tàu từ Sóng Bạc (dài 32 m) có hai pháo đuôi: nhìn về đuôi + chuột trái khi cầm lái, F sau pháo để tự ngắm, pháo thủ tự bắn kẻ đuổi. Hạn chế: tàu địch chưa có; pháo đuôi không bị bắn hỏng
- [x] AA13 Thuỷ thủ sang tàu cao hơn đi đúng thang (xếp hàng, không trèo chồng lên nhau)

Bổ sung cùng ngày
- [x] AA14 Pháo tầng dưới: biển yên thì thu nòng, đóng nắp cửa pháo; chiến đấu thì mở nắp rồi đẩy ra (~1,5 s), chưa ra xong chưa bắn
- [x] AA15 Góc lái kiểu AC4: sát đuôi tàu, lùi dần theo nấc buồm (tàu lớn nhất 114 m -> 60-76 m). Hạn chế: căng hết buồm thì buồm che biển ngay trước mũi, xoay chuột để nhìn
- [x] AA16 Căn cứ địch đổ bộ lên đánh đang sơ sài như đồ chơi: làm chỉnh chu, thêm nhiều chi tiết trên bờ

## Giai đoạn AB — Khang yêu cầu 25/12 (tối; làm sau khi phát hành AA)
- [x] AB1 Mua đạn: nhiều loại đạn cho tàu, có số lượng; hết loại nào thì không bắn được loại đó (tự quyết: save cũ được cấp sẵn một kho đạn; đạn tròn rẻ và cảng luôn cho một ít tối thiểu để không kẹt cứng khi hết tiền) — `scripts/ammo.gd`, bảng cảng tab Đạn pháo, kịch bản `ammo`. Hạn chế: súng quay đạn ghém chưa tính đạn; không bán lại đạn; đổi sang tàu nhỏ hơn thì đạn vượt sức chứa vẫn giữ
- [x] AB2 Khu tuyết (Băng Hải): ba tàu lớn kẹt băng (leo thang, xuống hầm, chìa khoá, ván giấu, đài quan sát, chỗ đào), hai đền tuyết có câu đố (Tuyết Sơn, Thông Trắng); lên hải đồ, lưu trong save. Hạn chế: tuyết vẫn rơi cả trong hầm và trong đền; chưa thử cho người đi theo leo thang / vào hầm cùng
- [x] AB3 Phát triển thêm trên đất liền
- [x] AB4 Đánh / bắn được người dân; có sao truy nã. Chém hụt, không trúng ai thì không lên sao; bắn súng thì dân hoảng loạn
- [x] AB5 Tháp pháo trên đất liền chi tiết hơn
- [x] AB6 Thêm hải đăng

## Giai đoạn AC — Khang yêu cầu 25/12 (tối)
- [x] AC1 Lia camera qua vật thể không được nhìn xuyên (đang cheat được) — `scripts/cam_guard.gd`, kịch bản `camguard`
- [x] AC2 Tàu lớn chỉnh cho thật hơn (ván vỏ chạy theo đường cong mạn, đai mạn, mã não + đai sắt, dây dưới xà, đuôi chạm vòm, sơn phai)
- [x] AC3 Buồm căng gió thì phồng cong (theo sức gió, thở theo gió giật)
- [x] AC4 (0.49) Lỗi leo xuống: bấm F leo xuống là bị đưa ngược lên đỉnh ngay khung đầu (tháp canh trên bờ cũng vậy)
- [x] AC5 Trên tàu ban đêm thiếu đèn, hơi tối (đèn bão trên boong, ánh đêm nhỉnh hơn)
- [x] AC6 Ngủ khi thuyền phó đang lái: tàu đi đúng quãng 8 giờ theo đường tự lái, né đất, tới nơi thì neo; gặp tàu địch (400 m) hoặc pháo đài thì dậy sớm (scripts/rest.gd, GM_SCENE=ngu)
- [x] AC7 12 giờ trong game (tính từ lúc nằm) mới ngủ được một lần, lưu trong save; bỏ chữ "lưu hành trình"; vẫn lưu ngầm khi ngủ, mỗi 90 giây và khi đóng cửa sổ
- [x] AC8 Bấm ngủ có cảnh đi tới giường, ngồi mép, nằm xuống, đắp chăn
- [x] AC9 Phòng thuyền trưởng thêm đồ; hải đồ trên bàn đứng sát bấm F mở

## Giai đoạn AD — Khang yêu cầu 25/12 (tối): áp mạn bằng móc câu
- [x] AD1 Địch thấp máu, bấm đổ bộ thì tàu mình bắn móc sang, hai tàu kéo lại gần dần. Trong lúc đó: đang lái thì buông lái, không bắn pháo hàng loạt được (tự vào khẩu pháo bắn thì vẫn được), tàu địch không bắn pháo vào mình; hai bên bắn súng tay qua lại
- [x] AD2 Còn cách một khoảng (chưa sát) đã đu dây sang được; tàu mình thấp hơn thì đu rồi bám thành tàu địch, leo lên đánh
- [x] AD3 Chiều ngược lại: tàu mình yếu, sắp nổ mà địch ở gần thì địch cũng bắn móc, kéo hai tàu lại và đổ sang đánh cận chiến

## Giai đoạn AE — Khang chơi thử 0.50.0 (26/12), làm trước AB
- [x] AE1 Xà buồm mũi (bowsprit) phải đi ra từ trong thân tàu như tàu thật, không lơ lửng trên trời. Kèm: bước lên xà mũi đi ra ngoài (F), A/D giữ thăng bằng, nghiêng quá thì rơi xuống biển
- [x] AE2 Tiện nghi theo cỡ tàu: không phải tàu nào cũng có súng trước + sau, hai bên, trạm xá, chỗ ngủ cho lính; tàu nhỏ ít tiện nghi
- [x] AE3 Trạm xá tàu lớn xây lại thành một khu đàng hoàng; tầng của thuyền phó chia 2 khu: một bên trạm xá, một bên thuyền phó
- [x] AE4 Đang bơi thì không chém được (hệ quả: đang bơi không còn đâm được cá mập, chờ Khang quyết)
- [x] AE5 Tàu địch đã bị chiếm: tàu mình quay trúng nó không làm nó nổ ngay
- [x] AE6 Đang giáp lá cà trên tàu địch: tàu địch cháy không được tự nổ khi mình còn ở trên đó
- [x] AE7 Cảng có pháo phòng thủ; tàu địch bắn tàu mình đang đậu thì cảng bắn trả
- [x] AE8 Mình rời tàu mà tàu bị bắn thì tàu tự bắn trả; thắng thì quay lại gần đón mình, thua thì thôi

## Giai đoạn AF — phát triển tiếp (Khang giao 26/12, treo máy cho AI làm; bắt đầu sau khi xong AB + AE)
- [x] AF1 Đền thờ bí ẩn lớn trên đất liền: nhiệm vụ khám phá nguyên ngôi đền, hải tặc hoặc hải quân đã vào trước (đánh hoặc lén qua)
- [x] AF2 Nhiệm vụ lén gài bom các tàu đang neo (tàu A, B, C). Hạn chế: chưa có pháo bờ bắn, chỉ bơi vào (chưa chèo xuồng). (Lính dập ngòi, xuồng tuần tra đuổi và đánh được: AF6)
- [x] AF3 Đất liền phong phú hơn, nhiều thứ tương tác được hơn: vào được 5 nhà lớn (toà thị chính Kim Sa, nhà thờ Vọng Hải và Đồi Nho, nhà hội Lam Hải và Lò Gốm), có người làm việc bên trong; nộp phạt, lệnh truy bắt, thắp nến, quyên góp, nấp trong toà giải tội, tin giá, chuyến chở hàng; ngoài phố có giếng, ghế, bảng cáo thị, chuông báo động, quầy bánh, xe ngựa đi nhờ (bài thử GM_SCENE=halls). Hạn chế: chỉ 5 nhà này vào được, các nhà lớn khác vẫn đóng; chỉ tầng trệt, chưa lên lầu; xe ngựa chạy thật vài mét đầu và cuối, quãng giữa chuyển cảnh; dây chuông là khúc thẳng, không mềm
- [x] AF4 Đất liền đang bị dồn ra hướng biển quá: xem lại bố cục, sửa cho hợp lý
- [x] AF5 Mở rộng bản đồ, thêm các đảo lớn
- [x] AF6 Rà các chỗ chưa hợp lý trong game và chỉnh: xuồng tuần tra đuổi / bị đánh được, lính dập ngòi, thuỷ thủ hết kẹt và hết bị nhấc trên boong, không nhìn / bắn xuyên vách, không nhặt đồ từ xa, đi nhanh, hợp đồng do thám, phế tích (bài thử GM_SCENE=hoply). Hạn chế: thùng bị dập ngòi mà thoát game thì được trả lại thùng chứ không nằm nguyên trên tàu; lần đầu gặp một cỡ tàu tốn thêm chừng 20 đến 100 ms để dò dải boong kín

## Giai đoạn AG — tối ưu (Khang giao 26/12, chạy song song với AF)
- [x] AG1 Đo lại lúc máy rảnh: FPS 4 cảnh nặng, thời gian vào game / dựng đảo, khựng hình, bộ nhớ (số đo, cách đo: `docs/perf-2026-12.md`)
- [x] AG2 Tối ưu theo số đo (xử lý mỗi khung, vật lý lúc đổ bộ, số node, số lần vẽ): áp mạn 109 người 54 -> 67 FPS, phố cảng trên đất liền 67 -> 81 FPS, bớt ~2.300 node, tàu kẹt băng 48 m hết khựng 205-238 ms lúc tới gần (còn 47-49 ms lần đầu)
- [x] AG3 Thời gian nạp game và bộ nhớ: dựng đảo 22,8 -> 11,7 s; bộ nhớ có cửa sổ 4,34 -> 4,14 GB (cảnh fps), bộ nhớ tĩnh 1.737 -> 1.585 MB
- [x] AG4 Chơi lâu vẫn mượt (rò bộ nhớ, kịch bản soak): soak 250 bước `bad_kinds=0`; node mồ côi 56 -> 0 (rò ở khuôn tàu, đã sửa); bộ nhớ tăng do cache có trần (khuôn tàu ~0,5 GB khi gặp đủ loại), không có rò không dừng. Còn lại: khựng 60-230 ms mỗi lần sinh tàu địch loại mới (dựng khuôn), xem `docs/perf-2026-12.md` mục 7
- [x] AG5 Bỏ hai nguồn khựng lớn nhất còn lại (có cửa sổ 1080p, máy yên, 2 lượt mỗi bên): sinh tàu địch loại mới 228-229 -> 27-30 ms, dựng đảo lớn chu_sa 294-319 -> 22-25 ms, vanh_ngoc 109 -> 28-30 ms, không còn khung nào quá 35 ms khi tàu chạy tới gần đảo; hình, va chạm, vật cản trùng bản cũ. Sửa kèm: pháo cảng ở đảo lớn bị vô hình. Hạn chế: đảo lớn dựng xong sau 5-8 s thay vì 2-3 s (bắt đầu từ 2.200 m); đi nhanh / hồi sinh thẳng tới đảo và tàu của nhiệm vụ vẫn dựng một mạch. Chi tiết: `docs/perf-2026-12.md` mục 9

## Giai đoạn AH — Khang chơi thử 0.51.0 (26/12, chiều), làm trước AF3
Chiến đấu tàu:
- [x] AH1 Tầm bắn: tàu lớn nhất không hạ tầm xuống gần được để bắn tàu nhỏ ở sát; phải thu tầm về gần được
- [x] AH2 Tàu đâm tàu thì cả hai đều thiệt hại; tàu nào có mũi sắt thì đâm đau hơn (tàu địch đâm cũng tính)
- [x] AH3 Tàu nổ thì chỉ văng mảnh tàu; bỏ thùng / hòm văng ra (sai logic)
- [x] AH4 Đổ bộ thắng tàu A rồi mà tàu B ở gần bắn vào tàu A: có tỉ lệ tàu A nổ (trúng lây tàu mình) hoặc chìm
- [x] AH5 Súng cối: tàu đã đổ bộ thắng rồi vẫn bị chọn làm mục tiêu và khai hoả được; phải bỏ
- [x] AH6 Đổ bộ lên bờ và chuyển qua săn cá: rời bánh lái, đứng trên boong cũng bấm F được, không bắt cầm lái
Săn cá lớn:
- [x] AH7 Lao trúng cá thì cắm luôn trên mình cá, không có sợi dây; phóng tiếp được ngay (đang lỗi: trúng một lần là không phóng được nữa), nhiều lao thì cá mất máu dần rồi chết
- [x] AH8 Dễ chơi hơn: chèo và ngắm dễ điều khiển, tầm / góc phóng rộng hơn, dễ trúng hơn
- [x] AH9 Xuồng chịu được 7 đến 10 lần (đang là 3), mỗi lần cá tấn công cách nhau lâu hơn
- [x] AH10 Lần cuối bị trúng: chuyển cảnh cá lao tới từ xa hoặc từ dưới nước lao lên, thuyền trưởng hô to bảo nhảy, mọi người nhảy xuống, xuồng vỡ tan; rồi trả lại điều khiển: mình và thuỷ thủ bơi về tàu, leo lên, bơi chậm thì bị cá cắn
- [x] AH11 Trong bãi săn không có cá cho tới khi chuyển qua săn; mỗi lần săn một con. Cá chết thì nổi lên mặt nước, máu loang, chuyển cảnh tàu kéo cá lên; rồi chọn: săn con to hơn, hoặc thôi và đi tiếp
Dưới nước:
- [x] AH12 Công trình dưới biển đa dạng: không chỉ xác tàu đắm một kiểu, có đền chìm, tàu đắm kiểu khác, vân vân
- [x] AH13 Làm lại hình các món vớt được khi bắn chìm tàu (rương, thùng, kiện hàng)
- [x] AH14 Dưới nước kín cả bản đồ: đâu cũng có đáy biển, nhiều loại cá, có hệ sinh thái
Bối cảnh (luật chung cho mọi công trình về sau):
- [x] AH15 Công trình theo bối cảnh châu Âu và châu Mỹ, không có châu Á: đổi đình, chùa, tam quan, mái cong đầu đao, lò rồng, đồi chè trên lục địa, hai đền tuyết, nón lá
- [x] AH16 Phương bắc có bộ tộc du mục sống trong nhà lều (làm cho giống thật): trang phục riêng, thuyền kiểu riêng khác tàu mình, có thuyền săn cá, công trình riêng

## Giai đoạn AJ — đồ hoạ như ngoài đời (Khang giao 27/12: "hiện tại như hoạt hình", game được nặng tới 5 GB)
- [x] AJ1 Ánh sáng, màu, trời, biển: phơi sáng và màu như ảnh chụp, bóng có ánh trời, mây có khối, biển sóng thật (không lốm đốm)
- [x] AJ2 Cây, cỏ, đất, đá: cây và đá quét ảnh, đất nhiều lớp, cỏ dày, hết đồi nhẵn xanh neon
- [x] AJ3 Nhà cửa, đồ vật: vật liệu quét ảnh, vết cũ, đồ đạc thật trên phố
- [x] AJ4 Tàu: gỗ, buồm, dây, sắt có vết dùng

## Giai đoạn AK — người, trang phục, động tác (Khang giao 27/12)
- [x] AK1 Người thật: dáng và mặt người thường, da, mắt, tóc, vải có thớ và nếp
- [x] AK2 Động tác: kiếm treo bên hông hoặc sau lưng, bấm mới rút; bắn xong có động tác nạp; mở rương, cạy khoá
- [x] AK3 Quân phục hoàng gia mỗi nước một kiểu
- [x] AK4 Mua trang phục: bậc từ cơ bản (viền trắng) tới huyền thoại (viền vàng), mỗi bộ tăng một chỉ số
  Bảng cảng có mục Trang phục: 14 bộ, 5 bậc (trắng, lục, lam, tím, vàng), mặc thử trên người thật trước khi mua. Mỗi bộ tăng một trong tám thứ: máu, sức chạy, nạp súng, cận chiến, súng, nín thở, khó bị thấy, giá chợ. Mua bằng vàng và vải / da; bộ đã mua thay lại miễn phí ở mọi cảng. Bộ đang mặc hiện cả trong cảnh phim, xuồng đổ bộ và lúc săn cá lớn. Hạn chế: chỉ thay đồ được ở cảng.
  Sửa kèm: quần thợ đóng tàu lòi gai vải trên cổ ủng (`tools/nguoi/va_ong.gd`)

## Giai đoạn AL — tàu (Khang giao 27/12)
- [x] AL1 Thêm loại tàu
- [x] AL2 Tàu cướp biển: boong bừa bộn, màu tối hơn

## Giai đoạn AM — bản đồ dày hơn (Khang giao 27/12)
- [x] AM1 Thêm công trình, làng, trại, tàn tích trên các đảo và lục địa đang có
  16 nơi mới trên đảo (`scripts/isle_sites.gd`): 3 làng (18 nhà, cạy cửa vào được), 3 cối xay gió có cánh quay, 3 nhà nguyện hoang có nghĩa địa, 2 trại đốn gỗ, 2 vườn cam, 1 lò gốm, 2 ruộng muối. Thêm 3 nơi ven đường trên lục địa. Mỗi nơi có người nói chuyện, hai chỗ nhặt tiền, biển tên, tới rồi thì hiện trên hải đồ. Kịch bản `noidao`: đi bộ vào được, sân phẳng, không lấn nơi khác, người không đứng trong đồ. Thời gian nạp không đổi. Hạn chế: không vào trong cối xay được
- [x] AM2 Nhà dân: cạy cửa vào trong cướp đồ
- [x] AM3 Dưới biển thêm chi tiết
- [x] AM4 Mở rộng bản đồ (xong ở giai đoạn AS: tám đảo mới)

## Giai đoạn AN — còn thiếu so với game cướp biển thế giới mở (Khang giao 27/12: xem lại AC4)
- [x] AN1 Lén lút giữa đám đông: đi lẫn vào nhóm người, nấp xe rơm, móc túi, nghe lén, bám theo
  `scripts/lurk.gd`: đống rơm và xe rơm ở mọi trại và thị trấn (F chui vào, từ đống rơm kéo lính vào được, huýt sáo gọi lính tới); đi giữa từ 2 người dân hoặc ngồi ghế thì lính khó nhận ra; đi rón rén sau lưng người ta mà móc túi, bị thấy thì lên truy nã; đứng gần nhóm đang nói chuyện mà nghe lén lấy tin đồn. `scripts/tail_job.gd`: hợp đồng mới "Bám theo" (không bị ngờ lần nào thì thêm 150 vàng, lộ thì lát sau thử lại). Kéo bằng tay không (rơm, bụi, vách, mạn tàu) không còn phun máu. Kịch bản `tratron`. Hạn chế: xe rơm chỉ để nấp, không kéo lính vào được; trong pháo đài chưa có rơm
- [x] AN2 Hạ gục từ trên cao, từ mép tường, từ chỗ nấp; ống thổi phi tiêu (ngủ / hoá điên)
  Lao từ trên cao và ống tiêu đã có từ trước (T1, T3). Thêm (`scripts/silent_kill.gd`): bám dưới mép vách kéo lính ngã xuống; bám lan can tàu địch kéo thuỷ thủ ngã xuống biển; cúi trong bụi kéo lính vào, xác khuất trong bụi nên đồng bọn không thấy. Bám vách mà huýt sáo thì lính tới đúng mép trên đầu. Kịch bản `haguc`
- [x] AN3 Đồn điền và kho hàng: lấy chìa khoá, mở kho, chuông báo động
  `scripts/plantation.gd`: 4 đồn điền (Cá Voi, Thạch Bàn, Mây Trắng, Sương Mù), mỗi nơi một nhà kho khoá, hai chuông báo động, hai ruộng ngô cao quá đầu cúi vào là khuất, 6 lính. Quản kho đeo chùm chìa bên hông: cúi sau lưng móc lấy, hoặc hạ rồi nhặt. Trong kho có 3 đống hàng (thuỷ thủ khuân xuống tàu, đầy hầm thì thôi) và một két tiền; vào tới két mà chuông chưa kêu thì thưởng 400 vàng. Đánh nhau 2 giây là có người chạy đi kéo chuông, kéo được thì 4 viện binh tới và tăng truy nã trên đảo có cảng; cắt dây hoặc hạ người đi kéo thì thôi. 5 ngày sau kho đầy lại
  Kèm theo: người trên đất gặp hàng rào hay dãy nhà chắn ngang thì dò đường vòng (`scripts/land_search.gd`), trước đây đứng cọ vào rào mãi. Hạn chế: chưa đo với cả tốp lính đuổi trong thành phố
- [x] AN4 Quán rượu: trò chơi bàn, xúc xắc, ẩu đả, tin đồn
- [x] AN5 Điểm quan sát mở bản đồ; hang buôn lậu dưới nước (hang: xong ở AM3); đoàn tàu chở hàng có hộ tống; thuỷ thủ hát trên tàu
  Điểm quan sát: đứng trên tháp (3,2 km), hải đăng (4,2 km), chòi cột buồm (2,2 km) thì đảo trong tầm nhìn hiện hình và tên trên hải đồ, sương mù nhìn gần hơn; cảng mới thấy từ xa chưa đi nhanh tới được (`Game.sighted`). Leo tháp của đảo còn hiện các nơi trên đảo (làng, đồn điền, trại gỗ...) ở bản đồ nhỏ. `diemcao`
  Đoàn tàu (`scripts/convoy.gd`): 2 tàu hàng nối đuôi, 2 tàu tuần tra kẹp hai bên, đi thẳng về một cảng, đi ngang người chơi ở 0,5 đến 1,2 km; 5 đến 9 phút một đoàn, dùng chung hạn mức 9 tàu. Bắn một chiếc thì cả đoàn hoảng, hộ tống quay ra đánh; mất tàu dẫn thì tàu hàng sau lên thay. Tàu hộ tống của tàu buôn lẻ trước đây chỉ có cái tên, sinh ra rồi mỗi chiếc đi một nơi: giờ cũng giữ chỗ cạnh tàu hàng. `doantau`
  Thuỷ thủ hát (`scripts/crew_song.gd`): một người hát, cả nhóm hùa vào điệp khúc, lúc biển yên, ban ngày, tinh thần từ 50, từ 5 người; báo động là im. `hatthuyen`. Hạn chế: mới có một bài (chỉ tìm được một bản hát thật là CC0), người hát chưa nhép miệng, chưa ai nghe thử bằng tai

## Giai đoạn AP — mượt (Khang giao 27/12: tối ưu FPS, chống giật)
- [x] AP1 Che khuất (phần cuối ở AS3), gộp khối xa, impostor, mức chi tiết theo khoảng cách
  0.57.0, Khang báo lag lúc bật hết cấu hình: mức Cao nhanh hơn chừng 20% (phố 60 lên 72 FPS, áp mạn 45 lên 55). MSAA 4x xuống 2x, bỏ mép bóng nắng loe, tắt bóng khe trong lúc áp mạn, vòng lặp người chỉ đi qua người trong tầm. Số đo và những thứ đã thử mà không ăn thua: `docs/perf-2026-12.md`. Hạn chế: chừng 6 giây đầu lúc quân tràn sang còn 50-55 FPS vì lính dò đường vòng quanh đồ (bảng nhớ của boong còn trống)
  0.58.0, Khang bảo giới hạn người lúc áp mạn: hai bên cộng lại tối đa 56 người trên boong (`BoardBattle.DECK_MAX`), mỗi bên 20 đến 36 chia theo quân số; tàu nhỏ không tới mức đó nên hiện đủ. Người còn lại đợi dưới hầm, ai ngã thì lên thay; xuống hầm vẫn thấy họ. Quân mình đánh mạnh thêm để bù phần đang đợi, trận vẫn dài như cũ. `boong`. Người đứng yên dưới hầm cũng thôi vẽ khi máy quay ở trên boong. Hạn chế: hết trận dựng lại cả 70 thuỷ thủ trong một khung (nằm ngay lúc chuyển cảnh)
- [x] AP2 Nạp shader trước, dựng rải khung, tàu nhiệm vụ / trùm không dựng một khung
  Xong phần tàu trùm: chiến hạm huyền thoại và tàu tướng dựng dần qua `_spawn_queue`. `khung GM_PART=trum`, 1080p, khung tệ nhất: huyền thoại 188-228 ms xuống 22-30 ms, tàu tướng 68-122 ms xuống 18 ms. Đi nhanh thẳng tới đảo lớn chưa dựng (`GM_PART=nhanh`): khung 740-890 ms nằm trọn trong lúc màn hình đen, khung người chơi thấy tệ nhất 31-38 ms; thử giữ màn đen lâu hơn thì chỉ còn 32-36 ms mà chờ thêm 0,3 giây nên không làm. Lần đầu đi bộ qua phố (`GM_PART=di`, 0.62.1, 1080p): 8.074 khung, 4 khung quá 25 ms, tệ nhất 50 ms, không khung nào phải dịch shader
  0.57.0: thuyền đoàn tàu địch dựng trong một khung làm game đứng 0,15-1 giây mỗi lần có tàu vào tầm 240 m, viện binh lúc áp mạn đứng 0,4 giây. Gốc là đồ đeo (`WornGear`) cắt lưới thân người, 20-40 ms mỗi bộ. Giờ tính ở luồng phụ và dựng dần từ lúc tàu còn cách 310 m (`scripts/crew_prep.gd`): khung nặng nhất 2,5 ms. Hạn chế: tàu hiện ra trong vòng 120 m (không đi từ xa tới) thì vẫn phải dựng tại chỗ, khựng như cũ; bỏ đoạn đó thì boong địch trống người 1-2 giây (`snipers` bắt được)

## Giai đoạn AQ — Khang chơi thử 0.58.0 (28/12, tối), làm trước mọi mục khác
Khang treo máy, bảo chia subagent, chạy tới 80% sức máy và không giữ lâu. Mỗi mảng một phiên con, luật chung ở `docs/cho-ai.md`.

- [x] AQ1 Nhà dân và trộm nhà
  - Nhà dân quá nhỏ, vào cướp thì màn hình giật: tìm gốc chỗ giật của máy quay trong nhà, sửa hẳn; nhà dân to ra vừa phải
  - Nhà giàu là dinh thự siêu to, nhiều phòng, đồ xịn; có lính canh; bị bắt gặp thì lên sao nhanh
  - Trộm nhà đôi khi ra đồ hiếm, đồ huyền thoại bán giá cao; có khi ra tin về kho báu / tàu đắm / di tích (`Charts.learn`)
  → 0.59.0: nhà dân rộng hơn, dinh thự hai tầng có tường rào, nhiều phòng, lính gác cổng và tuần trong nhà (`scripts/manor*.gd`), đồ hiếm / huyền thoại (`rare_loot.gd`), máy quay trong nhà viết lại (`house_cam.gd`). Kịch bản `dinhthu`, `nhacam`
- [x] AQ2 Truy nã, sau trận, độ trâu của tàu
  - Nhiều sao thì bị treo thưởng: ai cũng muốn giết mình lấy tiền (thợ săn tiền thưởng, dân, thuỷ thủ, tàu lạ)
  - Hết sao bằng hai cách: mua chuộc lính như cũ; hoặc thắng tàu hoàng gia của đúng nước đang truy nã rồi tha cho nó đi loan tin. Tàu khác không có nút đó
  - Thưởng sau trận không cứng "vá 45%" và "thêm 30% vàng": tính theo cỡ hai tàu, tàu nhỏ thắng tàu lớn thì được nhiều
  - Tàu trâu hơn: đang 2 loạt đạn là đối phương hết máu
  - Trên biển không bán được tù binh, chỉ ở cảng. Chọn giết thì ít tiền hơn bán, có cảnh bắc ván cầu ra biển, bắn cho rơi xuống nước
  - Thắng áp mạn thì lục được tin về kho báu / tàu đắm / di tích trên tàu đó (`Charts.learn`)
  → 0.59.0: `Ship.oak` (tàu càng dài vỏ càng dày), `spoils.gd`, `bounty.gd` (truy nã theo từng nước), `plank.gd`. Tự quyết: hối lộ chỉ xoá truy nã của nước tại chỗ; đã treo thưởng thì sao giảm chậm hơn. Kịch bản `truyna`, `trau`
- [x] AQ3 Động tác
  - Săn cá: cá chết còn sượng; kéo cá lên tàu thì cá phải rủ xuống theo trọng lượng
  - Leo lên / xuống thang: tay chân đang như rơi tự do, phải có động tác leo đặt đúng bậc
  - Khom người mà bắn thì súng vẫn ở tầm đứng; nạp đạn lúc khom / quỳ cũng sai
  → 0.59.0: cá mềm theo trọng lượng, tay chân bám đúng bậc (`ladder_line.gd`), ngắm / bắn / nạp ở thế quỳ (`low_pose.gd`). Tự quyết: đi cầu thang tàu chậm lại 1,9 m/s. Kịch bản `aq3`
- [x] AQ4 Âm thanh và nhạc
  - Âm thanh đang là phần yếu: thêm tiếng cho mọi phần trong game từ nguồn tự do
  - Cá phát hiện ra mình lúc săn cá đang dùng tiếng địch phát hiện: tách riêng
  - Nhạc chính chưa kịch tính, chưa cao trào: đổi
  → 0.59.0: 187 tiếng, 7 âm nền, 17 bài nhạc; nhạc theo tình huống, có quãng nghỉ; bảng ở `docs/am-thanh.md`. Chọn theo mô tả và số đo, chưa ai nghe bằng tai. Kịch bản `amthanh`
- [x] AQ5 Hải đồ
  - Mây trắng che chỗ chưa tới, phải đi mới mở ra
  - Phóng to, thu nhỏ, kéo; giao diện đang rối, làm lại cho gọn
  - Kho báu, tàu đắm, di tích biết được từ nhà dân và tàu địch hiện trên hải đồ. Chưa có manh mối mà vô tình tới thì vẫn đào / khám phá được; manh mối vẫn tìm được sau đó và ghi là đã giải
  → 0.59.0: `sea_chart.gd`, `charts.gd`, 62 nơi bí mật, sổ bí mật, lưới mây lưu trong save. Kịch bản `haido`
- [x] AQ6 Vũ khí và ra lệnh trên bờ
  - Không đổi vũ khí trên người nữa: phòng thuyền trưởng có kho vũ khí, đổi ở đó; ra ngoài mang gì dùng nấy
  - Đổ bộ: ra lệnh đi chung, đứng lại, chia ra, quay về tàu, tấn công mục tiêu chỉ định, bỏ chạy, đi rón rén, chia ra phục kích. (Phím Y đã có sáu lệnh mà Khang không biết: phải dễ thấy hơn)
  → 0.59.0: giá vũ khí ở phòng thuyền trưởng cả 19 tàu và ở căn cứ, phím 1 / 2 chỉ rút / cất; bánh xe 8 lệnh (Y). Kịch bản `kho`, `lenh`
- [x] AQ7 (làm ở 0.60.0: AR1 và lượt soát động tác) Rà các thao tác, hành động phi logic khác rồi sửa (sau AQ1–AQ6)
  - [x] Cửa kẹt khi đứng áp ngay giữa cửa rồi bấm F (nhà thờ, toà thị chính, nhà dân): cửa mở vào trong mà vẫn coi người đứng ngoài là vật cản. Giờ chỉ vướng khi cánh quay lại gần người. Kịch bản `halls` phần `bam`
  - [x] `tratron`, `noidao`, `dongtac rut_chem_trung` lúc đạt lúc hỏng là do bài thử (sao truy nã còn sót; thú rừng cắn dồn; địch đỡ đòn ngẫu nhiên), đã sửa bài thử
  - [ ] `quan khong_ai_lan_vao_nhau`, `noclip` trong trận: còn lúc đạt lúc hỏng. Đo hai lượt mỗi bản: giẫm qua xác 20-51 lần ở 0.58.0, 30-32 lần ở 0.59.0 (Long Vương), sâu chừng 10 cm
- [x] AQ8 Khung hình đứng trong bão: lần đầu thấy vòi rồng, sóng độc, tia sét sau mỗi bản cập nhật thì card hình phải dịch shader ngay lúc đó (đo với bộ nhớ đệm trống: 85, 405, 444, 160 ms). Giờ `FX.warm_up` dịch sẵn lúc vào game, shader dùng chung: còn 21-42 ms. Kịch bản `bao` (có cửa sổ)

## Giai đoạn AR — hoàn thiện sau 0.59.0 (Khang giao 29/12: "tiếp tục phát triển đi", chạy tự động tới 85% sức máy, chia bớt cho HP)
Mỗi mảng một phiên con, luật chung ở `docs/cho-ai.md`. Ưu tiên cái đã có cho đúng và mượt, không thêm nhiệm vụ mới.
Mất điện 15:54 29/12 xoá các thư mục làm việc trong `/private/tmp`; phần dở dựng lại từ nhật ký phiên rồi làm nốt.

- [x] AR1 Người không lấn người, không giẫm xác (phần còn lại của AQ7 và X10)
  - Gốc: đẩy nhau ra sau khi đã lấn thì chậm một nhịp, kẹt lâu thì cho đi xuyên. Giờ `Bodies.limit` chặn ngay ở từng bước chân; xác chắn lối thì nhấc chân bước qua; lối hẹp thì xoay ngang vai lách
  - Xà buồm hai tàu áp mạn không cắt nhau nữa (`apman`: 0 trên 190 cặp tàu). `tautour` tám tàu, `noclip` trận Long Vương và sinh hoạt, `quan` đạt
  - Hạn chế: đang kẹt cứng lúc báo động, hay người chơi vướng thuỷ thủ đứng trạm trong lối hẹp, thì hai người vẫn chạm nhau thoáng qua. Thỉnh thoảng một xác lún chừng 0,2 m ở bậc boong Long Vương. Không chen qua nhau được nên áp mạn trên thuyền nhỏ nhất dài hơn (17 trận mỗi bản, người chơi đứng ngoài: 151 so với 103 giây)
- [x] AR2 Rà mọi thao tác của người chơi: bảng từng động tác ở `docs/ra-dong-tac.md`, kịch bản `ar2`
- [x] AR3 Trên bờ: máy quay trên lầu, dinh thự ở Chu Sa và Vành Ngọc, nấp trên cát, tiếng chân lính, dân và lính phản ứng hợp lý
- [x] AR4 Trận biển: tàu máy nhìn trước đường đi, tự thoát cạn, không bắn qua đồng minh (`ship_pilot.gd`); cú đâm tính theo khối lượng, tốc độ, góc chạm và vỏ tàu (`ship_ram.gd`); ba trùm báo trước cú nguy hiểm
  - Đo bằng robot mức người chơi thường (`duel GM_ROBOT=thuong`), Thần Phong chưa nâng cấp: thắng Bạch Cốt 5/5, Hỏa Long Đỏ 2/5, Sương Ma 3/8; nâng cấp thêm thì hai trùm đầu 2/2, Sương Ma 1/2
  - `laitau`, ba khu, chừng 140 tàu-phút mỗi bản, tính trên 10 phút: đâm nhau 2,51 còn 0,14 lần, mắc cạn 0,43 còn 0, bắn lạc trúng đồng minh 1,36 còn 0,07
- [x] AR5 Mượt: dựng người và tàu rải nhiều khung, bảng tra mặt boong, kết thúc trận áp mạn 101 ms còn 24 ms
  - FPS (Long Vương, 1920x1080, hai lượt; 0.59.0 trong ngoặc): phố 72 (68), áp mạn 118 người 68 (58), bão 82 (78), căn cứ 73 (73)
  - Số node khi chơi lâu không tăng dần: `playtest` 40 phút đi từ 41,8k tới 44,9k, cao nhất 46,8k, 0 lỗi
  - Hạn chế: sân và trong dinh thự 57–58 FPS, dưới mốc 60
  - 0.60.1: robot `playtest` không tới sát được ông cào muối là lỗi thật. Bờ đất ruộng muối dốc 60 độ mà người chỉ bước lên được tới 58 độ, nên bờ 30 cm chặn như tường. Hạ còn 55 độ: đi thẳng tới ông từ 24 hướng, trước 11 hướng bị chặn, giờ 3 (vướng đụn muối, xe cút kít)
- [x] AR6 Sau khi gộp AR1–AR5: AM4 mở rộng bản đồ → làm ở giai đoạn AS

## Giai đoạn AS — làm nốt phần còn mở (Khang giao 30/12: "các phần còn lại làm cho xong luôn đi")
Bản đồ: hải đồ đã rộng 39 x 27 km mà có vùng trống bán kính 4 đến 6 km, nên **lấp vùng trống, không nới khung** (lưới mây trong save giữ nguyên). Đảo mới nối vào CUỐI `world.islands`, sau bốn đảo lớn cũ: `last_port` trong save là số thứ tự. Không thêm nhiệm vụ mới, không nét châu Á.

- [x] AS1 Hai đảo lớn có cảng: Đảo Vách Gió ở tây bắc (-11300, -11300: vòng đá đứng, tu viện đổ, trạm cá voi, hang) và Đảo Vườn Nho ở bắc (9800, -11200: nhà truyền giáo, trang trại nho, cối xay). Robot đi bộ hết 161 đoạn lối mòn, tới 16/16 nơi, tàu rời bến được. Sửa trên đường đi: lối mòn xuyên gò hang, nhà bến đè lên lối ra hải đăng (`GM_SCENE=daolon GM_PART=duong:<đảo>`)
- [x] AS2 Sáu đảo nhỏ ở vùng trống (`small_isles.gd`): Đèn Khuya (trạm đèn có nhà người gác), Cờ Vàng (nhà cách ly bỏ hoang), Đá Phiến (mỏ đá có cần cẩu gỗ), Mắc Cạn (xóm người sống trong vỏ tàu), Tháp Gãy (tháp canh gãy bên vách biển), Hòn Khói Cá (xóm hun khói cá) (`GM_SCENE=noidao`)
- [x] AS3 Dinh thự trên 60 FPS (`house_veil.gd`: tường nhà che phố phía sau). Đo cùng lúc, 1920x1080, đồ hoạ Cao: trong nhà 70,8 → 75,8, ngoài sân 68,3 → 72,0 FPS; bản 0.61.0 đã gộp: 73,7 và 76,7. Con số 57–58 ghi trước đây chủ yếu do lúc đo máy đang bận, phần tăng thật chỉ chừng 5 FPS
- [x] AS4 Áp mạn trên thuyền nhỏ nhất (`boarding2 GM_PART=long GM_SHIP=thuyen_chai GM_TOC=1`): hết đợt mà một người còn đi về chỗ là trận vẫn tính đang chạm nhau nên không ai tràn sang; ra lan can thì cắt đường nhau. Trước 8 trận: 133 giây, dài nhất 234, lặng tới 68. Sau 16 trận: 118 giây, dài nhất 167, lặng tới 16. Tàu lớn `hoang_long` 8 trận: 135 giây, dài nhất 175

## Giai đoạn AT — Khang chơi thử 0.61.0 (31/12), làm trước mọi mục khác
Thứ tự: lỗi (AT1) → luật chơi (AT2) → tính năng (AT3) → hình ảnh, nội dung (AT4). Mỗi nhóm xong thì ra một bản.

AT1 — lỗi
- [x] AT1.1 Người đổi màu áo sau trận áp mạn, cả nhân vật chính (nghi do tràn `instance uniform`, xem mục lỗi 30/12 bên dưới; đo lại màu trước / sau trận)
- [x] AT1.2 Áp mạn khi có hai tàu địch: tàu thứ hai đông thuỷ thủ đứng ở pháo mà không bắn cho tới khi áp mạn xong
- [x] AT1.3 Mất tính năng đi rình, phục kích địch: tìm vì sao, trả lại
- [x] AT1.4 Dưới khoang, chỗ hẹp: tàu chạy là người chơi bị giật theo
- [x] AT1.5 Lính đuổi tới cầu cảng thì đi xuyên qua cầu, không bước lên cầu
- [x] AT1.6 Người chơi còn bị kẹt, lọt vào một số góc
- [x] AT1.7 Võng: thuỷ thủ không nằm được, chỉ thấy ngồi ghế
- [x] AT1.8 Phòng thuyền phó và phòng bệnh: vách chung hở khe, bỏ vách chung
- [x] AT1.9 Buồm rách sai: rách thì sợi vải rủ tủa xuống; không để mảnh vải lơ lửng khi xung quanh đã rách hết
- [x] AT1.10 Heo rừng ở bắc cực: thú đúng vùng, thêm loài khác

AT2 — luật chơi
- [x] AT2.1 Gió: xuôi gió nhanh, ngược gió chậm, tàu càng to càng chịu gió
- [x] AT2.2 Lên 5 sao quá dễ: chỉnh lại
- [x] AT2.3 5 sao: tàu săn mình hạ một bậc, bớt dồn dập, có đường thoát
- [x] AT2.4 Tàu mình đắm lúc 5 sao thì về 0 sao
- [x] AT2.5 Săn cá: cá mạnh và đánh nhanh hơn, nhất là cá nhà táng; bỏ kiểu lùi lại lấy đuôi đập
- [x] AT2.6 Đang săn cá thì tàu khác chủ động lánh ra; ở quá gần thì vẫn đánh
- [x] AT2.7 Sửa tàu, vá buồm, sửa pháo đều trừ tài nguyên
- [x] AT2.8 Đạn súng cầm tay cũng tốn, phải mua; mỗi súng 2–3 loại đạn
- [x] AT2.9 Phá cửa / bẻ khoá: lính đứng gần thì ngăn lại, lên sao; đập cửa ồn kéo lính tới, bẻ khoá thì ít hơn
- [x] AT2.10 Thoát game ở đâu thì vào lại ở cảng gần nhất

AT3 — tính năng
- [x] AT3.1 Thắng áp mạn: tàu địch nổ sau 1 phút, tính từ lúc thắng dù có sang hay không; trong lúc đó leo sang lục đồ được; hết giờ thì cảnh phóng về tàu mình, tàu địch nổ, tàu mình mất máu
- [x] AT3.2 Cảnh ngắn lúc áp mạn: bắn móc, rời tay lái rút kiếm, anh em hét; bị áp mạn thì cảnh bị móc và mặt thuyền trưởng địch giận dữ
- [x] AT3.3 Thuyền phó cầm lái: chọn né tàu địch từ xa hoặc đánh trên đường đi
- [x] AT3.4 Hiện số lính trên tàu, bị đánh nhiều thì vơi dần
- [x] AT3.5 Manh mối về nhà không khoá cửa: chỉ rõ trên bản đồ / màn hình
- [x] AT3.6 Thêm vũ khí và súng, có kiếm dài đôi đeo hai bên hông hoặc sau lưng

AT4 — hình ảnh, nội dung
- [x] AT4.1 Màn hình nạp có thanh chạy, có hiệu ứng
- [x] AT4.2 Giao diện vào game làm lại cho đẹp
- [ ] AT4.3 Đổi tên game (Khang chọn tên)
- [x] AT4.4 Tàu kẹt băng làm lại cho thật: vỏ ván cong liền, buồm vải rách, băng dồn, tuyết trên boong (`frost_kit.gd`)
- [x] AT4.5 Ba tàu lớn mới: Viễn Dương 69 m, Hải Đế 74 m, Ngai Biển 85 m (5 tầng, 28 pháo mỗi mạn)
- [x] AT4.6 Sáu cảng mới: Sao Mai, Cánh Buồm, Gió Tuyết (cảng tuyết), Nắng Vàng, Đá Trắng, Chân Mây

## Lỗi nhỏ còn lại sau 0.61.0 (bộ kịch bản bắt được, đều có từ trước)
- [x] Log phiên chơi 30/12 dài 22 MB, hơn 100.000 lỗi `Too many instances using shader instance variables`: Godot mặc định chỉ có 4.096 suất `instance uniform`, mỗi người ăn 4 suất (có vũ khí chừng 7), đứng yên ở cảng đã hết 3.750. Nâng `buffer_size` lên 262144 (16.384 suất, thêm 3 MB). Thêm ba tàu hải quân có thuỷ thủ cạnh mình: trước 556 lỗi, sau 0. Chưa có trong bản đã cài; chưa biết trước đó hỏng gì trên hình
- [x] (0.62.1: ô không vẽ thì mặt va chạm dìm xuống -130 m, đáy do SeaFloor lo) Biển sâu sát lục địa: vài chỗ mặt va chạm của lục địa (-26 m) nằm trên đáy tính toán (-66 m), ví dụ (-4371, 1984). Chỉ gặp khi lặn sâu ở đó (`daybien`)
- [x] `tratron GM_PART=theo` ở Vọng Hải: lỗi của robot chứ không phải của nhiệm vụ (nó lùi xuyên vào nhà dân nên bị hô trộm, rồi đứng sau tường nên không nghe được). Sửa robot: 2 trên 2 lượt đạt
- [x] (0.62.1: dò đường vạch lối xuyên góc gờ miệng hầm, chỗ `Bodies.limit` cấm bước vào; giờ dùng chung một luật. `thuyen_chai` trước 4 trên 6 lượt chạy có người kẹt, giờ 0 trên 10; 8 tàu nhỏ khác 48 trên 48) `tautour`: lúc cả tàu đổi trạm, đôi khi một người kẹt trong lối hẹp (0.60.1 cũng vậy, tàu nào kẹt thì tuỳ lượt). Có thể cùng gốc với `chua`: tàu còn hai người, 2 trên 9 lượt người mang sắt không tới được khẩu pháo
- [x] (0.62.1: tính cả hướng nhìn; 442 người, 0 nhầm) `loimoi`: hai người dân đứng sát nhau thì chữ [F] hay chỉ sang người kia (6 trên 305 người; 0.60.1 là 9)
- [ ] `aq3`, `dongtac` (mục súng) đo theo giờ thật nên trượt khi máy bận; chạy `--fixed-fps 60` thì đạt

- [x] Áo tự đổi màu sau trận đổ bộ (Khang báo 31/12), cả người chơi: bảng màu áo chỉ có 1.024 hàng, vừa vào game đã dùng 928, đầy thì đè lên hàng đầu tiên, tức đúng người chơi và thuỷ thủ. Giờ hàng nào còn người mang thì không ai đè, hết chỗ thì nới bảng. Kịch bản `mauao`: trước 928 trên 928 người bị đổi màu, giờ 0

## Lỗi nhỏ còn lại sau 0.54.0
- [x] Bám tường rồi treo cứng, giữ S không xuống được (robot gặp ở Vọng Hải). Tường nhà ngang tầm sàn gác bị tính là vách đất vì `terrain_height` trả về cả sàn trong nhà: quanh các vách thử, 128 trên 281 lần bám là kẹt. Giờ chỉ tính đất đá thật, chỗ ngực áp vào phải có chỗ bám, giữ S mà hết chỗ bám thì buông xuống đất. Kịch bản `leo`: 157 lần bám, 0 kẹt
- [x] Lính chạy tại chỗ cạnh cột buồm lúc áp mạn (`cat_song`): kẹp giữa cột và cọc nắp hầm, mỗi ba khung giật 1 cm nên tưởng còn đi được. Xét tốc độ trung bình, dò đường vòng ngay lần đầu. `playfix GM_FOE=cat_song` 8 trên 8 đạt
- [x] Thuỷ thủ tàu lớn không tìm được đường lên boong lái (`SNAP`): boong lái `hoang_long` cao hơn boong chính 1,23 m nên bị coi là khác tầng; và đang dò đường mà phải đánh thì sau đó không dò lại. `boarding2` tàu lớn trước 7 lần nhấc người một lượt; giờ phần lớn lượt là 0–3, đều ở thang hầm. Hạn chế: thỉnh thoảng một pháo thủ kẹt giữa thùng hàng và mạn, đứng đó tới hết trận
- [x] Trận áp mạn tàu lớn có lúc giằng co 5–8 phút (có từ trước 0.54, chừng 1 trên 4 trận). Ba chỗ: viện binh giữ tàu của địch không bao giờ rời hầm mà vẫn tính là còn quân; hai bên đổi tàu cho nhau thì không ai quay lại; chỗ đứng ở lan can rơi vào kẽ bịt kín giữa pháo và thùng. Sau khi sửa: 42 trận, dài nhất 238 giây
- [x] Tàu bị đánh chìm ngay ngoài cảng thì tàu mới hiện ra trước họng súng kẻ vừa bắn chìm mình, có thể chìm (mất 20% vàng) liền mấy lần. Giờ tàu máy quanh cảng được dời ra ngoài tầm nhìn lúc màn hình còn tối (`world._shoo_enemies`)
- [x] Thuỷ thủ `hoang_long` không về được trạm vì đồng đội đứng chắn (dò đường chỉ biết đồ đạc): giờ bỏ qua điểm có người đứng, men quanh người. `crew`: từ không xong sau 60 giây còn 15 giây
- [x] Thuỷ thủ đi vòng quanh đồng đội mãi (lỗi mới từ lần sửa trên: dò đường tính hai người cách nhau 0,42 m còn `Bodies` giữ 0,55 m). Giờ dùng chung một khoảng, chỉ tránh người thật sự nằm trên đường, hai người đi ngược chiều thì mỗi người tránh một bên. Bị đẩy khỏi miệng hầm thì tính lại lộ trình thay vì bị nhấc xuống. `tautour` 4 tàu: 0.54.0 nhấc 19 lần trong 3 lượt, giờ 7 lần trong 6 lượt. Hạn chế: thuyền `duoc_troi` thỉnh thoảng vẫn nhấc một người đi chừng 0,5 m cạnh miệng hầm
- [x] Hợp đồng bám theo hỏng mà không báo gì ở Kim Sa: đường của người đưa tin ra quá 220 m từ tâm phố thì đám đông bị ẩn. Giờ đường dừng trong 185 m
- [x] Va chạm trong trận áp mạn (`noclip`). Bốn nguyên nhân: bảng dáng nằm của `LayBody` đo từ thân người cũ, lệch 10–13 cm (giờ có `noclip GM_PART=dang` canh); bàn chân, bàn tay xác không chắn ai; đầu gờ miệng hầm bỏ trống 25 cm vật cản (giờ `Bodies` đẩy nhẹ ra, đặt vật cản cứng thì bịt lối trên thuyền nhỏ); tốc độ đuổi không trừ phần bị đẩy lùi nên cả đám chạy tại chỗ, dồn vào chân cột buồm mà không dò đường vòng. `than_phong` 40–45 giây, tốc độ thật: giẫm xác 127–173 lần xuống 24–63, chân xuyên gờ hầm 15–31 xuống 1–5. Phép thử cũ chạy nhanh gấp 3 nên đo ra nhiều va chạm không có thật, giờ chạy đúng tốc độ. Hạn chế: ở lối hẹp giữa miệng hầm và cột buồm, người đánh nhau vẫn có lúc chạm chân tay xác, hoặc lấn vai nhau (dưới 2% số mẫu, đôi khi gần trùng chỗ)
- [x] Thuỷ thủ giẫm lên gỗ miệng hầm lúc tàu chạy yên (`noclip GM_PART=life`): bộ dò đường vạch lối ngay trên đầu gờ, giờ tính đắt thêm như xác nằm (`DeckSearch.WOOD_R`). 15 trạm trên 8 tàu nhỏ (kéo buồm, pháo, dự bị) nằm ngay miệng / chân thang nên ai lên xuống cũng phải lách xuyên người: dời ra (`Crew.at_mouth`), `tools/crew_spots` canh luôn. Phần "sinh hoạt" giờ đo ở tốc độ thật. `hai_yen` chạm gỗ 6-9 lần mỗi phút xuống 0-1. Hạn chế: hai người gặp nhau ở lối hẹp vẫn có lúc quệt vai (1-4 lần trên 3.000-9.000 mẫu) nên `noclip` có thể còn báo FAIL ở mục này; chân sát thùng hắc ín trên `duoc_troi` 8 cm; tàu nhỏ kín xác thì có khi một xác lấn mép xuồng
- [x] Người bị đồng đội chắn trong lối hẹp cứ đổi điểm kế liên tục nên đồng hồ kẹt về 0 mãi, không bao giờ xin đường: xét thêm quãng còn lại tới đích (`Fighter._trip_t`). `tautour GM_SHIPS=hai_yen` 24 trên 24 lượt đạt
- [x] Bọt trắng rời khỏi mạn, mảng trắng ở đuôi tàu đứng yên: shader giờ dùng bề ngang thật ở mực nước của từng tàu (`Ocean.form_of`)
- [x] Tiếng hô "Nhảy!" và sáu câu ra lệnh lúc đổ bộ (`order_*`), tiếng Việt và tiếng Anh
- [x] Robot `playtest` lên Tháp Mỏm Đá, Đảo Rùa: gặp bảng đổ bộ thì chọn chỉ thả neo
- [x] Người bưng đồ trong quán rượu đứng khựng mãi giữa đường (có từ 0.54.0): bỏ sớm điểm góc rồi cắt vào góc bàn. Chung mã với mọi người trong nhà lớn (`HallCrowd._travel`). 200 giây trong game: trước đưa 1 đến 3 lượt, giờ 4 lượt và dọn 2 đến 3 lượt
- [x] Thuỷ thủ kẹt mãi trong lối hẹp trên tàu nhỏ (`en_bien`, có từ trước 0.56): hai pháo thủ có trạm ngay trong lối 0,4 m giữa bệ pháo và miệng hầm, họ vào chỗ thì người phía mũi bị nhốt, có khi là người phải về cầm lái. Giờ người đi xin đường, người đứng chắn bước ra chỗ trống rồi về trạm (`scripts/give_way.gd`). `tautour GM_SHIPS=en_bien`: đổi trạm cả tàu, trước 35 trên 42 lượt có người kẹt, giờ 0 trên 18
- [x] Thuỷ thủ xuống hầm không được trên `hai_yen` (cùng dịp): người lo buồm đứng cạnh miệng thang đẩy lệch người sắp xuống, mã tính lệch 0,3 m vẫn là tới nên đi dọc boong rồi quay lại mãi. Giờ phải đặt chân đúng miệng thang, vướng người thì xin đường. Trước 6 trên 12 lượt kẹt, giờ 0 trên 18
- [x] Thuỷ thủ bị nhấc thẳng tới trạm (`SNAP`) trên `long_vuong` và `manh_ho`: gọi đi việc khác lúc đang ở giữa cầu thang thì lộ trình chỉ ngang qua thành thang; đứng lệch trong khe giữa hai bệ pháo thì không lách ra được; cùng một đích chỉ dò đường vòng một lần. `ahtau` trước 13 đến 18 lần nhấc một lượt, giờ 0 trong 3 lượt; `tauhoa` trước 4 đến 12, giờ 0
- [x] Sóng lọt vào lòng tàu (Khang báo 28/12). Hai gốc: sóng đập mạn thả vành bọt rộng tới 13 m và vài trăm giọt nước đứng yên ngoài biển, tàu chạy tiếp nên khoang lướt xuyên qua chúng (cả lúc vào bến); và mặt nạ nước cũ chỉ là hình vẽ gần đúng, chỉ bật khi đứng hẳn dưới khoang, tàu mạn phình thì hở ở mũi. Giờ nước nào nằm trong vỏ tàu nổi thì không vẽ, theo đúng lưới vỏ, tính cả lúc chúi nghiêng, nhìn từ đâu cũng vậy (`shaders/hull_cut.gdshaderinc`, `Ocean.cut_into`); giọt và bụi nước sát tàu không thả khi đang ở dưới khoang. Soi bằng `canh`: `nuochong 1` rồi `quet`, `dapsong`. Hạn chế: 4 tàu gần nhất trong 160 m; đứng dưới khoang thì không thấy nước toé ngoài lỗ pháo
- [x] Robot chơi 40 phút: số node 44k lên 52k rồi chững, xem lại nếu còn tăng. 0.60.0: không tăng (xem AR5)

Chạy thử nhiều phiên cùng lúc: `tools/run.sh` tự xếp hàng (từ 0.54.0 mỗi lượt ăn ~3,3 GB RAM: đặt `GM_SLOTS=3`; CPU <= 90%, còn RAM; CPU chạm 90 độ thì mọi phiên nghỉ tới khi còn 72 độ). Ghi sức khoẻ máy: `tools/may.sh` (cần `macmon`, cài bằng brew). Luật cho phiên AI: `docs/cho-ai.md`.
