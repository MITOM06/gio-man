# Gió Mặn

Game cướp biển thế giới mở, 3D, chạy native trên macOS (Apple Silicon). Dựng bằng **Godot 4.7** + GDScript, code 100% do AI viết.

Một vùng biển 39 x 27 km với 46 đảo, 15 cảng và một dải lục địa: lái tàu, đấu pháo, áp mạn, trèo nhà, lẻn vào dinh thự, lặn xác tàu, săn cá, buôn bán và dựng đồn điền.

Bản hiện tại: **0.61.0**. Lịch sử từng bản ở cuối file; việc sắp làm ở [ROADMAP.md](ROADMAP.md).

| | |
|---|---|
| ![Màn hình bắt đầu](docs/screenshots/01-man-hinh-bat-dau.jpg) | ![Thị trấn cảng](docs/screenshots/02-thi-tran.jpg) |
| ![Leo tường nhà](docs/screenshots/03-leo-nha.jpg) | ![Đu qua lan can lên tàu](docs/screenshots/04-treo-man-tau.jpg) |
| ![Giông bão](docs/screenshots/07-giong-bao.jpg) | ![Xác tàu đắm](docs/screenshots/08-xac-tau-dam.jpg) |
| ![Chòi quan sát](docs/screenshots/06-choi-quan-sat.jpg) | ![Nâng cấp tàu](docs/screenshots/10-nang-cap.jpg) |
| ![Đám đông ở cảng](docs/screenshots/11-dam-dong.jpg) | ![Pháo đài trên biển](docs/screenshots/12-phao-dai.jpg) |
| ![Săn cá đuối bằng lao móc](docs/screenshots/13-san-ca.jpg) | ![Đảo núi lửa](docs/screenshots/15-nui-lua.jpg) |
| ![Đảo Vườn Nho](docs/screenshots/16-vuon-nho.jpg) | ![Vòng đá đứng trên Đảo Vách Gió](docs/screenshots/17-vong-da.jpg) |
| ![Xóm người sống trong vỏ tàu mắc cạn](docs/screenshots/18-xom-vo-tau.jpg) | ![Hải đồ (ảnh từ bản 0.6)](docs/screenshots/14-hai-do.jpg) |

## Chơi

Tải bản đóng gói ở [Releases](https://github.com/MITOM06/gio-man/releases) (lần đầu mở: System Settings → Privacy & Security → Open Anyway).

Mở `/Applications/Gió Mặn.app` → màn hình bắt đầu (Tiếp tục / Các hành trình / Cài đặt). Có 3 ô lưu; dữ liệu ở `~/Library/Application Support/GioMan/` (`save.json` là ô 1, `save2.json`, `save3.json`).

| Cầm lái | |
|---|---|
| W / S | thêm buồm / hạ buồm (3 mức); thuỷ thủ ở chân cột kéo, thiếu người thì buồm lên chậm. Đã căng hết mà bấm W nữa (hoặc đã hạ hết mà bấm S nữa): camera lùi ra một chút; bấm ngược lại thì về |
| A / D | bẻ lái |
| Chuột, lăn chuột | xoay góc nhìn, gần / xa |
| F (cạnh một khẩu pháo mạn tàu mình) | tự đứng khẩu đó (cả tầng dưới): thuyền trưởng nhồi đạn cùng tổ (nhanh gấp đôi), nạp xong thì ngắm bằng chuột (trái / phải trong cung bắn, lên / xuống: tầm 35–300 m), chuột trái khai hoả khi đang chiến đấu, F rời pháo. Khẩu đang đứng không nằm trong loạt bắn chung |
| F (gần súng quay trên boong) | đứng súng quay ở lan can: ngắm bằng chuột, chuột trái bắn đạn ghém, mỗi phát hạ tối đa 3 người gần đường ngắm (tầm 90 m, nạp 5 giây, chỉ khi đang chiến đấu) |
| X | đổi đạn pháo mạn: tròn / xích (làm tàu địch chậm 12 giây, sát thương 40%) / nặng (tầm ngắn, gấp đôi). Mở sau khi nâng Pháo mạn nặng cấp 1 |
| Nhìn về đuôi + chuột trái (tàu từ Sóng Bạc) | bắn hai pháo đuôi; đi bộ thì F ngay sau hai khẩu để tự ngắm; rời lái thì pháo thủ tự bắn kẻ đuổi theo. Pháo tầng dưới của tàu lớn thu vào khi biển yên, vào chiến đấu mới mở nắp và đẩy ra |
| B | thả thùng thuốc nổ sau đuôi (tối đa 3, hồi 12 giây; không tự nổ: chỉ nổ khi tàu địch cán vào hoặc bị bắn trúng) |
| Space (giữ, lúc chiến đấu) | thuỷ thủ nấp: đạn đánh bớt 60%, không bắn được |
| Z (giữ) | ống nhòm: soi tàu (hạng, máu, pháo, người, giá trị); dùng được cả khi đi trên boong / trên bờ. Trang bị Ống nhòm thì soi xa gấp đôi |
| P | thuyền phó: đổi người, lên cấp, lên sao, ghép mảnh (chiêu mộ ở quán khi đang ở cảng) |
| V | rung chuông vào chiến đấu / thôi (tàu thù trong 450 m hoặc bị bắn thì tự vào). **Chỉ khi chiến đấu mới bắn được pháo** |
| Chuột trái, Q / E | bắn pháo mạn đang nhìn / mạn trái / mạn phải (chỉ những khẩu đã nạp); nhìn về phía mũi thì chuột trái bắn súng bắn đuổi |
| Chuột phải (giữ) | ngắm pháo bằng tay: hiện đường bay của đạn, hạ / nâng camera để chỉnh tầm |
| T | pháo cối (cần nâng cấp), nổ lan |
| F | cập cầu tàu (ở cảng), thả neo (gần bãi biển) hoặc hạ xuồng săn (ở bãi săn); cập / neo xong bạn đứng trên boong rồi tự nhảy xuống (tàu mạn cao thì leo thang mạn) |
| R | rời bánh lái, đi lại trên boong; người giữ lái đi theo điểm đến đã đặt, chưa đặt thì giữ hướng và tránh đất (không còn ai ở bánh lái thì tàu trôi thẳng). Có địch gần: địch vẫn đánh, thuyền phó (không có phó thì người lái) bỏ hải trình, quay mạn đánh trả và cho pháo bắn; tàu đang neo thì đứng yên mà bắn |
| Chuột phải trên hải đồ (`M`) | đặt điểm đến cho người lái; bấm lại vào dấu để huỷ |
| G | quăng móc áp mạn tàu địch đã mất hơn nửa thân tàu và đang trong tầm móc (khi đi bộ trên tàu địch: gài thuốc nổ). Móc cắn vào mạn rồi dây kéo hai tàu sát dần; bạn buông lái, không bắn loạt được nữa nhưng tự đứng pháo (F) vẫn bắn, tàu bị móc thôi nã pháo, hai bên bắn súng tay. Còn hở chừng 7 m đã đu dây sang được (tàu kia cao hơn thì bám thành rồi trèo lên). Tàu mình còn dưới 30% mà địch khoẻ ở gần thì chính chúng quăng móc và đổ quân sang trước |
| Lao thẳng vào tàu địch khi đang chạy nhanh | húc |

| Đi bộ (trên bờ và trên boong) | |
|---|---|
| W A S D, Shift, Space | chạy, nước rút, nhảy |
| C (bấm) | cúi lén / đứng dậy; cúi trong bụi rậm thì lính gần như không thấy |
| R | rút kiếm / tra kiếm vào vỏ. Lúc thường tay không, kiếm nằm trong vỏ, súng trong bao; yên một lúc thì tự tra (tự tay bấm R rút thì cầm mãi). Cầm kiếm trần giữa phố thì dân dè chừng, lính tuần nhắc cất đi (không tính truy nã) |
| Chuột trái khi kiếm còn trong vỏ | rút kiếm (khoảng nửa giây), bấm tiếp là chém liền; địch đã áp sát thì rút chém luôn một nhịp |
| Chuột trái | chém, bấm liền ra combo ba nhát (lính đỡ được hai nhát đầu, nhát cuối thì không); đứng sau lưng lính chưa phát hiện thì thành hạ gục lén |
| F / chuột trái khi đứng cao hơn lính 2–12 m (mái, tháp, đang bám vách) | lao xuống hạ gục, không mất máu vì rơi; hai tên đứng sát nhau thì hạ cả hai |
| T | huýt sáo: tên gần nhất trong 18 m đi tới chỗ vừa huýt (nhớ lẩn đi trước khi nó tới) |
| 3 / E (đi bộ) | đổi / dùng đồ ném: tiêu ngủ (40 giây), tiêu phát cuồng (15 giây), đạn khói (che 8 giây), dao ném. Mua ở cảng, mục Vũ khí |
| Q (giữ) | đỡ đòn kiếm từ phía trước |
| Space khi đang cầm kiếm và di chuyển | lăn né |
| Chuột phải (giữ) + chuột trái | lấy súng từ chỗ đeo ra ngắm, bắn. Bắn xong tự nạp từng bước (cắn giấy, đổ thuốc, bỏ đạn, thông nòng, kéo cò) khi đứng hoặc đi chậm; chạy, chém, bị đánh thì ngừng rồi nạp tiếp phần còn lại |
| 1 / 2 | rút / cất kiếm, rút / cất súng đang mang (cầm súng thì chuột trái là giơ lên bắn ngay). Đổi sang món khác: F trước kho vũ khí trong phòng thuyền trưởng, hoặc ở căn cứ |
| X | ăn thịt thú (hồi máu); đứng ở bếp tàu thì nấu thịt cho anh em |
| L | xem thư trong chai đã nhặt |
| Y (trên bờ, có anh em đi theo) | bánh xe ra lệnh, rê chuột rồi bấm chuột trái, hoặc giữ Y rồi thả, hoặc bấm số: 1 đi theo, 2 đứng lại, 3 chia ra giữ các ngả, 4 tấn công mục tiêu đang nhìn, 5 rón rén phục kích (bấm lại để hô xông lên), 6 bảo vệ thuyền trưởng, 7 rút về xuồng / tàu, 8 bỏ chạy. Chuột phải trên ô 2 và 3: chỉ chỗ |
| F ở bánh lái, gần bờ | bảng **đổ bộ** (tàu chạy chậm, bờ trong 300 m): ← → chọn số người, Enter đổ bộ, 1 đi một mình (tự chèo), 2 chỉ thả neo. Xuồng lớn chở tối đa 7 người, từ người thứ 8 hạ xuồng thứ hai |
| F (mở rương, nhặt đồ, thắp đèn, kéo cần...) | có động tác thật; đồ chỉ về tay lúc tay chạm vật, bước đi hoặc bị đánh trước đó thì bỏ dở |
| F | nói chuyện, mở rương, hạ gục lén, cầm lái, leo dây / leo thang tháp / thang mạn, xuống / lên hầm, mở / đóng cửa khoang thuyền trưởng, ngủ (giường thuyền trưởng), kiểm kho, phát rượu (bếp), tù binh (buồng giam) |

| Leo trèo và lên xuống tàu (không dịch chuyển, đều là động tác) | |
|---|---|
| Giữ Shift + W lao vào tường nhà, vách đá, đá lớn | bám vào leo; W A S D leo lên / xuống / ngang |
| Space + W khi đang leo | bật người lên cao hơn |
| Space / C khi đang leo | nhảy ra khỏi tường / buông tay |
| Leo tới mép (mái nhà, đỉnh đá, lan can tàu) | tự đu người qua mép đứng lên trên |
| Nhảy hoặc rơi trúng tường | chụp lấy tường mà bám |
| Ra sát lan can, hướng ra ngoài + Space | nhảy qua lan can (sang cầu tàu, xuống biển); khi áp mạn thì đu dây sang tàu địch |
| Giữ Shift chạy vào tường | chạy thẳng lên vài bước rồi leo |
| Shift + Space khi đang chạy | nhảy xa (qua khe giữa hai mái nhà) |
| Bơi hoặc chạy (từ cầu tàu) vào mạn tàu | bám mạn trèo lên, tới lan can thì đu qua lên boong |
| Rơi trúng boong tàu | đáp xuống boong |
| Đi bộ vào miệng cầu thang giữa boong | đi xuống tầng dưới; mỗi tầng có thang đi tiếp xuống (góc nhìn vẫn sau lưng) |
| F ở mép thang mạn (khi cập cảng) | leo xuống cầu tàu / leo lên tàu |

| Dưới nước | |
|---|---|
| Lội ra chỗ sâu, hoặc nhảy qua lan can tàu | xuống biển (từ chòi quan sát: Space để lao xuống) |
| W A S D, Shift | bơi, bơi nhanh |
| C (giữ) / Space (giữ) | lặn xuống / ngoi lên; khi đã chìm, W bơi theo đúng hướng nhìn |
| Chuột trái | chém (cá mập) |
| F | mở rương dưới đáy |

| Xuồng săn | |
|---|---|
| W A S D | chèo; không bấm thì hai người chèo tự giữ cự ly với cá |
| Rê chuột, chuột trái (giữ rồi thả) | ngắm vào giữa màn hình theo mọi hướng, gồng rồi phóng lao; chuột phải để nhìn gần |
| F | về tàu |
| F | chèo về tàu |

Chung: `M` hải đồ (bấm vào cảng đã ghé để đi nhanh khi đang cầm lái), `J` nhật ký nhiệm vụ, `H` bảng điều khiển (tự đổi theo lúc đang cầm lái / đi bộ / bơi / ngồi xuồng), `Esc` tạm dừng (có Cài đặt, về màn hình chính, gọi thuỷ thủ đón khi bị kẹt).

## Có gì

- **Đồ hoạ:** gỗ tàu, cát, cỏ, đá dùng texture ảnh chụp; bầu trời có mây trôi theo gió, sao đêm, mây bão; mặt biển ánh nắng xuyên đỉnh sóng, bọt sát mạn; thân tàu ướt và bám rêu ở mớn nước; cây, dừa, bụi có tán lá thật ở gần; thảm cỏ quanh chân (tắt ở mức đồ hoạ Thấp). Từ 0.32: tone mapping ACES, nắng có khối và bóng mềm 4 tầng, sương tán xạ phía mặt trời; biển phản chiếu trời theo góc nhìn, nước ven bờ trong thấy đáy và ngả xanh ngọc, sóng bạc đầu theo gió, vệt nước và sóng xoè sau đuôi tàu; công trình trên bờ (đá lát, kè, hải đăng, tường vôi, gạch, mái ngói, mái rơm) dùng vật liệu ảnh chụp theo kích thước thật.
- **Biển:** hải đồ rộng 39 x 27 km, 46 đảo; 15 cảng (12 trên đảo, 3 trên lục địa), 2 pháo đài, đảo núi lửa, phế tích trong rừng, hang, rạn đá ngầm; 12 điểm lặn. Hải tặc (cờ đen) tấn công khi thấy, tàu buôn (cờ xanh) bị bắn thì chạy, tàu tuần tra (cờ trắng) săn bạn khi bị truy nã; tàu buôn lớn đi thành đoàn có hộ tống.
- **Vũ khí:** mang một món cận chiến và một khẩu súng; mua ở bảng cảng, mục **Vũ khí**. Kiếm cong, dao găm (nhanh, tầm ngắn), rìu đổ bộ (chậm, rất đau, 600 vàng), kiếm dài (tầm xa nhất, 900); súng ngắn, súng loe (bắn chùm, cận chiến, 1200), súng trường kíp (hai tay, xa và đau, nạp 5 giây, 1800). Súng dài không cầm thì đeo chéo lưng; kiếm dài và rìu đeo hông hoặc lưng, súng ngắn đeo ngực hoặc giắt thắt lưng tuỳ chọn (cùng mục đó hoặc bảng Cài đặt, nhớ theo file lưu). Lính và thuỷ thủ cầm đủ loại; xạ thủ bắn qua mạn dùng súng trường.
- **Chế độ chiến đấu và khẩu lệnh:** vào trận thì chuông tàu đổ hồi, thuỷ thủ bỏ việc về trạm, nhạc đổi; khi lái có tiếng hô khẩu lệnh (căng / hạ buồm, nhổ / thả neo, khai hoả, cháy, thủng, áp mạn…). Giọng tạo bằng Piper, ghi công ở `licenses/voice-SOURCES.md`.
- **Chiến lợi phẩm:** chiếm được tàu thì ngoài vàng và hàng còn chọn thêm một: vá thân (gỗ theo cỡ tàu bại so với tàu mình) / vét thêm vàng, hàng (theo cỡ, loại tàu bại) / tha tàu cho về báo tin (chỉ tàu hoàng gia, bớt truy nã của đúng nước đó theo cỡ tàu) / gửi tàu về hạm đội; nút ghi sẵn con số sẽ nhận (`scripts/spoils.gd`). Truy nã tính riêng từng nước, từ 2 sao có tiền thưởng treo trên đầu: tàu hoàng gia, thợ săn, băng cướp cùng đuổi, trên bờ có dân đi báo lính và thợ săn tìm tới (`scripts/bounty.gd`). Tù binh chỉ bán được ở cảng; giữa biển thì xử trên ván cầu (`scripts/plank.gd`) hoặc thả. Bấm Esc coi như chọn vá.
- **Chiến hạm huyền thoại** (dấu đầu lâu đỏ trên hải đồ): Bạch Cốt (lao húc), Hỏa Long Đỏ (rải thùng nổ, nã cối), Sương Ma (giữ cự ly, bắn rất trúng, kéo theo sương). Lại gần hang thì xuất hiện; hạ một lần được 8.000–16.000 vàng và đủ mảnh một thuyền phó Huyền thoại.
- **Bản đồ kho báu:** đánh chìm (18%), chiếm tàu (40%) hay mở rương (35%) đôi khi được mảnh bản đồ; đủ 3 mảnh thì hiện vòng tím trên hải đồ kèm lời chỉ (đảo nào, phía nào). Lên đảo tìm, đứng gần có dấu X trên bản đồ nhỏ, bấm F đào: 600–1.000 vàng nhân theo cỡ tàu đang lái (khoảng 1.400 lúc đầu, 5.000 cuối game), rượu rum, đôi khi mảnh thuyền phó.
- **Lục địa Đông Lam** ở tây nam (hải đồ mở rộng): đồi núi, rừng, bãi biển lên bờ được; thủ phủ Cảng Lam Hải có tường thành, dinh trấn thủ; pháo đài Mũi Ghềnh Đá; làng chài Rạch Dừa, Bãi Dài, Gò Sim. Từ 0.31 bờ lục địa dài gấp đôi, thêm **Phố Kim Sa** (phố bàn cờ, chợ có mái, toà thị chính có tháp đồng hồ, xưởng đóng thuyền, pháo đài vuông), **Thành Vọng Hải** (thành tròn trên đồi, gác chuông), **Làng Ruộng Muối**, **Làng Lò Gốm** (lò hình chai, sân phơi gốm), **Làng Đồi Nho** (nhà thờ dòng tu tường trắng, vườn nho); đường đất nối mọi thành và làng, đi bộ được.
- **Công trình cổ** (0.31): 7 nơi của người Sóng Đá xưa (đền, hang triều, lăng, xác tàu mắc cạn, tượng khổng lồ đổ, tháp canh, vòng đá). Lại gần thì ghi lên hải đồ; mỗi nơi có bia chữ (đọc đủ 3 và 6 bia được mảnh bản đồ kho báu), rương và một món đồ cổ bán ở cảng; bốn nơi có câu đố (xoay tượng, kéo đòn bẩy đúng thứ tự, cần mở song sắt, thắp bát lửa). Khám phá hết cả 7 được thêm 3.000 vàng.
- **Trên bờ và dưới biển:** cảng có hải đăng, kè đá, kho, sạp chợ, triền đóng tàu; đảo hoang có xóm chài nhà sàn hoặc phế tích; đáy biển quanh mọi đảo có san hô, tảo bẹ, đá, sò, đàn cá.
- **Gài thuốc nổ:** đi bộ trên tàu địch bấm G đặt thùng (ngòi 10 giây, chạy khỏi tàu!); gài trong kho thuốc súng (F) thì cả tàu nổ tung. Mang tối đa 3 thùng, 240 vàng ở cảng mục Vũ khí, chiếm tàu được thêm 1.
- **Săn thú trên đảo:** lợn rừng (húc lại), nai, dê núi, khỉ, rắn độc (cắn kèm nọc), cá sấu ở bờ nước một số đảo. F ở xác để lột thịt, da; may Áo da thú, Túi đạn da, Bao kiếm da rắn ở mục Trang bị; X để ăn thịt (hồi máu), ở bếp tàu là nấu cho anh em (+nhuệ khí).
- **Chai thư:** 16 chai (8 trôi biển có ánh loé, 8 dạt bãi cát), 4 bộ chuyện của vùng biển; mỗi chai 150 vàng, đủ bộ có thưởng thêm. Phím L xem bộ sưu tập; hỏi chủ quán 250 vàng để khoanh một chai trên hải đồ.
- **Trang phục:** bảng cảng mục Trang phục: 14 bộ, 5 bậc (viền trắng, lục, lam, tím, vàng), mỗi bộ tăng một chỉ số khi đang mặc; xem thử trước khi mua, bộ đã mua thay lại miễn phí.
- **Trang trí tàu:** bảng cảng mục Trang trí: 9 màu sơn thân, 7 màu viền, 8 màu buồm (có buồm sọc), 7 cờ riêng; xem thử trước khi mua, món đã mua dùng lại miễn phí, đổi tàu vẫn giữ.
- **Trên tàu:** tàu từ Bão Táp trở lên có khoang thuyền trưởng dưới lầu lái (F mở cửa; giường ngủ; bàn hải đồ, F mở xem). Miệng hầm có cửa: F để mở / đóng, thuỷ thủ tự mở khi đi qua. Tầng pháo dưới có pháo thật sau từng lỗ.
- **Quốc gia và băng hải tặc:** Đông Lam (cờ lam sao trắng), Xích Thạch (đỏ vạch vàng) đang đánh nhau; Bạch Hải (trắng sóng lục) là liên minh buôn trung lập giữ Cảng Bình Minh. Ba băng hải tặc: Đầu Lâu, Rắn Lục, Cá Nhám, đánh cả nhau. Mỗi cảng thuộc một nước, có cờ ở đầu cầu tàu; hải đồ tô màu lãnh hải. Tàu buôn, hải quân, hải tặc tự bắn nhau theo quan hệ; tàu chìm vì tàu khác để lại thùng hàng trôi, chạy tàu qua là vớt.
- **Căn cứ** (Đảo Mỏ Neo, cờ xanh trên hải đồ, gần Cảng Bình Minh): lên đảo, tới bàn sổ sách bấm F. Bốn công trình, mỗi cái ba cấp: quán rượu (sinh vàng khi đang chơi), xưởng (+5% máu tàu mỗi cấp, ghé là được vá), lò đúc súng (+4% sát thương pháo mỗi cấp), bến hạm đội (+1 chỗ, +10% vàng mỗi chuyến).
- **Hiểm hoạ trong giông:** vòi rồng đi lang thang, hút tàu vào và xé dần (vòng trắng trên bản đồ nhỏ). Sóng độc là bức tường nước ập tới: quay mũi hoặc đuôi vào sóng thì mất 4% máu, ăn ngang mạn mất 17%, chao và dễ thủng; giữ Space để giảm thêm.
- **Hạm đội:** tối đa 6 tàu (thêm chỗ ở bến căn cứ), quản ở bảng cảng mục **Hạm đội**. Chuyến buôn 15 phút (an toàn), đi cướp 25 phút (lãi gấp 2 kèm ít hàng, tàu nhỏ mất 28%), dò la 20 phút (1 mảnh thuyền phó). Hạm đội là thu nhập phụ, không bằng tự đi đánh. Thời gian chỉ trôi khi đang chơi. Có thể bán tàu.
- **Thuyền phó:** 16 người, bốn độ hiếm (Thường 4% mỗi kỹ năng, Hiếm 6%, Sử thi 8% × 2 kỹ năng, Huyền thoại 10% × 2). Phó đứng ở bánh lái, cầm lái khi bạn rời đi, hô khẩu lệnh (mỗi người một độ trầm bổng) và cộng sức cho tàu: nạp pháo, kéo buồm, bẻ lái, tốc độ, sát thương, giáp, sửa chữa, nhuệ khí, giáp lá cà, vàng. Được tặng Tư Đờn lúc đầu. Quán rượu bày 3 người đổi theo ngày (600 / 2.500 / 9.000 vàng; Huyền thoại không bán). Nâng cấp 1→10 bằng vàng, sao 1→5 bằng mảnh. **Tàu tướng** (sao vàng trên hải đồ): đánh chìm được 4 mảnh, áp mạn chiếm được 10; tàu hải tặc thường đôi khi rơi 1 mảnh. Đủ 10 mảnh thì chiêu mộ.
- **Lái tàu có quán tính:** tàu càng to càng ì; bẻ lái thì đáp chậm, còn đà quay sau khi trả lái, thân trượt ngang và nghiêng khi vào cua; hạ buồm còn trôi khá xa. Tàu địch cũng vậy.
- **Thời tiết và ngày đêm:** một ngày 16 phút; quang, mây, mưa, giông bão (sóng lớn, sét), sương mù sáng sớm. Đêm, mưa, sương làm lính khó thấy hơn.
- **Nhiệm vụ:** hợp đồng ở quán rượu (ám sát, cướp tàu, kho báu, do thám, phá tàu) và chuỗi cốt truyện 14 bước hai hồi: hồi 1 "Tấm hải đồ rách" (6 bước, săn bốn mảnh hải đồ tới Kho vàng Mắt Bão), hồi 2 "Người Sóng Đá" (8 bước: lên lục địa hỏi chuyện ở Kim Sa, Vọng Hải, đọc bia và giải câu đố ở các công trình cổ, hạ Lão Đào Mộ và Sương Ma, đào kho 12.000 vàng). Save đã xong hồi 1 thì nạp vào là mở hồi 2.
- **Phá tàu:** ba tàu có tên thả neo cạnh một đảo hoang, mỗi tàu 7 người canh, hai xuồng tuần tra chèo vòng quanh. Thả neo ở xa, bơi vào (đêm khó bị thấy hơn, giữ C lặn thì khuất), leo lên từng tàu, xuống kho thuốc súng bấm F gài thuốc nổ ngòi 4 phút; các thùng nổ nối đuôi nhau. Bị thấy thì cả vụng báo động rồi nhổ neo đi săn, vẫn xong được bằng cách đánh chìm; không để báo động thì thưởng thêm 60%. Bản chính: chủ quán Bến San Hô giao sau khi xong 2 nhiệm vụ. Thùng dự trữ mua ở mục Đạn pháo, lên tàu mình là tự lấy.
- **Săn cá lớn:** 4 bãi săn ở rìa bản đồ, không có cá bơi sẵn; xuống xuồng (F trong bãi) mới có đúng một con. Lao trúng thì cắm lại trên thân cá, rút cây khác phóng tiếp (cá đuối 8 cú mạnh, cá mập 9, cá voi sát thủ 11, lưng gù 14, nhà táng 16). Cá sắp đánh thì quay mặt lại quẫy nước (hoặc giơ đuôi): chèo tránh, hoặc phóng trúng hai cú mạnh để nó bỏ cuộc. Xuồng chịu 8 cú, hư dần; vỡ thì cả nhóm nhảy xuống bơi về tàu, cá đuổi người chậm nhất. Hạ được cá: thưởng ngay (vàng, da, dầu, răng), tàu kéo cá lên mạn, rồi chọn săn con to hơn (có mức trần) hoặc thôi (`scripts/hunt.gd`, `hunt_scenes.gd`, `hunt_swim.gd`; thử: `GM_SCENE=sanca`).
- **Pháo đài:** bắn sập 4 tháp pháo (pháo đài bắn trả, đứng yên thì bị nã pháo cối), đổ bộ hạ chỉ huy để chiếm; chiếm xong được sửa tàu miễn phí và lộ kho báu quanh đó.
- **Thị trấn:** khoảng 33 người mỗi cảng (đi dạo, chợ, quán, phu khuân hàng, lính tuần); dân đánh trúng, bắn trúng được (bị thương, chết, xác nằm lại), truy nã chỉ tăng khi trúng người; chém hụt thì người đứng sát giật mình né ra, nổ súng thì dân hoảng loạn bỏ chạy rồi lát sau quay về, lính tuần chạy tới xem. Chủ quán, thợ đóng tàu, lính gác, người trong cốt truyện chỉ gục rồi tỉnh lại; trẻ con không bị thương (`scripts/civilians.gd`, thử: `GM_SCENE=ab4`).
- **Nhà lớn vào được (AF3):** toà thị chính Kim Sa, nhà thờ Vọng Hải và Đồi Nho, nhà hội Lam Hải và Lò Gốm. Bấm F mở cửa, trong nhà có người làm việc. Toà thị chính: nộp phạt 300 vàng mỗi sao, nhận hai lệnh truy bắt mỗi ngày. Nhà thờ: thắp nến, quyên góp lấy nhuệ khí, nấp trong toà giải tội cho lính mất dấu. Nhà hội: tin giá các cảng, mỗi ngày một chuyến chở hàng (`scripts/halls.gd`, `hall_shell.gd`, `hall_kit.gd`, `hall_crowd.gd`; thử: `GM_SCENE=halls`, chia `GM_PART=di,nguoi,viec,tron,luu,pho`).
- **Vật dùng được ngoài phố và trên đường (AF3):** giếng uống nước, ghế nghỉ, bảng cáo thị (xé được tờ truy nã của mình, mỗi ngày một lần), chuông báo động gọi lính chạy tới, quầy bánh nhân thịt, xe ngựa đi nhờ giữa các nơi trên đất liền (`scripts/street.gd`).
- **Truy nã:** đánh tàu buôn thì lên sao, tàu tuần tra kéo tới; hối lộ lính gác ở cảng để xoá.
- **Kinh tế:** gỗ, sắt, vải, đường, rum lấy từ tàu địch / rương; chợ ở xưởng tàu giá khác nhau theo cảng và theo ngày; nâng cấp tàu (giáp, pháo, nạp đạn, buồm, kho, súng mũi, pháo cối, mũi húc) và trang bị nhân vật (áo da, súng hai nòng, đồ lặn, ống nhòm).
- **9 loại thuyền** mua ở thợ đóng tàu, dựng bằng code: thân có nẹp, lỗ pháo, cầu thang, thang dây, chòi quan sát, các tầng dưới boong. Thông số ở `scripts/game.gd`.
- **Hư hại và sửa trên biển:** thân dưới 40% thì thuỷ thủ rảnh xuống hầm lấy gỗ, sắt rồi tới chỗ trúng đạn vá dần, tối đa về 40% (mỗi miếng vá +4% tốn 2 gỗ + 1 sắt; đang báo động thì vá chậm một nửa; hết vật liệu thì ngừng). Trúng đạn có thể làm **rách buồm** (đạn xích rách nhiều): rách 100% còn 45% tốc độ, buồm hiện lỗ thủng; thuỷ thủ vá bằng vải. Đạn trúng sát khẩu pháo có thể **bắn hỏng pháo**: nòng bật khỏi bệ, bệ vỡ cháy đen, mạn đó mất ô bắn; thuỷ thủ sửa bằng 4 sắt mỗi khẩu (đang báo động thì chậm một nửa, vừa trúng đạn thì ngưng 15 giây), hoặc vào xưởng ở cảng (gồm cả buồm, pháo). Đứng cạnh khẩu hỏng, ở bảng cầm lái hay bảng tạm dừng đều thấy đang sửa tới đâu hoặc vì sao chưa sửa. Tàu địch cũng rách buồm, hỏng pháo nhưng không tự sửa.
- **Sinh hoạt trên tàu:** lúc biển yên, pháo thủ và người dự bị tự đi làm việc: lau boong, tựa lan can ngắm biển, câu cá ở đuôi tàu, tán gẫu thành nhóm, sửa chữa quanh chân cột, ăn uống ở bếp, nghỉ ở phòng ngủ, khuân hàng trong kho; ban đêm có người nhảy múa. Có tàu thù gần, áp mạn hoặc bạn vừa bắn thì **báo động**: mọi người bỏ việc chạy về vị trí. Tàu địch cũng vậy (tàu buôn đang yên thì sinh hoạt, bị bắn thì chạy về pháo). Mỗi thuỷ thủ một bộ đồ riêng.
- **Trạm xá:** khoang dưới boong có giường bệnh (1 giường ở Thuyền Chài, 2 / 4 / 6 / 8 giường theo số tầng ở tàu lớn hơn). Thuỷ thủ còn dưới 60% máu (đang báo động: dưới 35%) tự xuống nằm, người dự bị thế chỗ; hồi 1% máu mỗi giây, khỏi thì dậy về vị trí. Vết thương nhẹ tự lành chậm lúc yên. Máu thuỷ thủ giữ qua trận và lưu cùng hành trình. Đứng cạnh giường hoặc mở bảng tạm dừng để xem ai đang chữa và còn bao lâu.
- **Nhuệ khí:** thuỷ thủ của bạn có nhuệ khí (hiện ở bảng cầm lái). Người chết, thân tàu trúng đòn thì tụt; thắng trận, cập bến, ngủ ở cabin thì lên; biển yên thì hồi dần (tàu có bếp nhanh gấp 3). Ở bếp bấm F để phát rượu (1 rum mỗi 8 người, +30). Từ 80 trở lên nạp pháo và kéo buồm nhanh hơn 10%; dưới 50 thì chậm dần, đáy 60%.
- **Giao lái theo hải đồ:** chuột phải lên hải đồ để đặt điểm đến, rồi `R` rời bánh lái: người lái nhổ neo, kéo buồm, vòng qua đảo và pháo đài thù, tới nơi thì hạ buồm thả neo. Có địch gần thì bỏ hải trình chờ lệnh.
- **Đầu hàng và tù binh:** tàu địch mất nhiều người (nhất là thuyền trưởng) hoặc thân nát thì nhuệ khí tụt; đang áp mạn mà tụt sâu thì số còn lại đầu hàng. Mỗi người ngẫu nhiên xin theo bạn (nếu còn chỗ) hoặc bị giam (Thuyền Chài 2 chỗ … Long Vương 16). Ở buồng giam bấm F: xử lấy tiền thưởng hoặc thả; bán thì phải đang ở cảng (cũng có tab **Tù binh** trong bảng cảng).
- **Cháy và thủng:** đạn trúng có thể gây cháy trên boong hoặc thủng dưới mực nước (tàu chậm, mất máu dần). Người dự bị và kéo buồm tự chạy tới dội nước / đóng ván; tàu thiếu người thì rút pháo thủ, cùng đường mới tới người lái. Cháy trong kho thuốc súng mà không dập trong 25 giây thì nổ.
- **Đấu súng và giáp lá cà:** tàu địch ở dưới 60 m thì người dự bị và kéo buồm hai bên ra lan can bắn súng qua lại (người trên chòi cũng bắn). Áp mạn: phần lớn nhảy sang, một phần ở lại bắn yểm trợ, người dưới boong chạy lên nhảy đợt sau; địch cũng nhảy sang tàu bạn.
- **Pháo:** mỗi cặp khẩu trái–phải có một tổ hai người. Bắn mạn nào thì tổ nạp lại mạn đó, mạn mình đầy thì chạy sang mạn kia; hai người nạp đúng thời gian, một người chậm gấp đôi, không ai thì khẩu im. Đạn trúng tàu làm người quanh chỗ trúng bị thương / chết và có thể làm hỏng khẩu pháo gần đó (sửa ở cảng). Tàu địch cũng vậy: lại gần (~240 m) là thấy đủ người thật của nó.
- **Đạn pháo:** tàu mình có kho đạn, bắn viên nào trừ viên đó: loạt mạn và khẩu tự đứng bắn loại đang nạp (X đổi, bỏ qua loại đã hết), súng mũi và pháo đuôi dùng đạn tròn, pháo cối dùng đạn cối, thùng thuốc nổ thả đuôi lăn từ kho ra. Hết loại nào thì không bắn được loại đó; hết loại đang nạp thì tự chuyển sang loại còn trong kho (ưu tiên đạn tròn) và báo một dòng. Mua ở xưởng tàu của cảng (nút Đạn pháo, mở tab Đạn pháo của bảng cảng): đạn tròn 1 vàng, đạn xích 3, đạn nặng 4, đạn cối 12, thùng thả đuôi 20; sức chứa theo cỡ tàu (đạn tròn 100 + 45 mỗi khẩu pháo mạn: Thuyền Chài 280, Long Vương 1 720). Chiếm tàu địch thì thu thêm đạn trong kho của nó. Hết tiền mà kho đạn tròn còn dưới 40 viên: cập cảng được cho không cho đủ 40. Tàu địch, pháo đài, pháo cảng không dùng kho đạn. Số đạn chỉ hiện khi đang chiến đấu, đang ngắm bắn hoặc đang đứng pháo. Thử: `GM_SCENE=ammo` (`tools/ammo_test.gd`, in `AMMO OK`).
- **Thuỷ thủ:** mỗi người một vị trí: lái, 2 người mỗi cặp pháo, kéo buồm, chòi quan sát, còn lại dự bị nằm ở phòng ngủ / bếp. Ai chết thì người ở vị trí kém quan trọng hơn đi bộ tới thế (kể cả từ tầng dưới lên). Người chết là mất; thuê thêm ở chủ quán rượu (nút **Thuê thuỷ thủ**) hoặc tab **Thuỷ thủ** trong bảng cảng (100 vàng/người, tối đa = số chỗ trên tàu: Thuyền Chài 10 … Long Vương 68).
- **Trên tàu:** đi lại, cầm lái, leo dây lên chòi quan sát, đi bộ xuống từng tầng.
- **Các tầng và khoang:** số tầng theo cỡ tàu (bảng dưới). Kho hàng xem được sức chứa; cabin thuyền trưởng ngủ 8 giờ (12 giờ trong game mới ngủ được một lần; thuyền phó vẫn đưa tàu đi theo hải trình trong lúc bạn ngủ, gặp địch hoặc pháo đài thì đánh thức) và có hải đồ trên bàn; game tự lưu ngầm mỗi 90 giây và khi đóng cửa sổ; bếp phát rượu; buồng giam giữ tù binh; phòng ngủ và bếp là chỗ người dự bị nghỉ; cháy trong kho thuốc súng thì nổ.

| Thuyền | Dài × mạn nổi (m) | Tầng dưới boong | Khoang |
|---|---|---|---|
| Thuyền Chài, Én Biển, Hải Yến | 18–26 × 3,2–3,4 | 1 | phòng ngủ, kho (có lồng giam), cabin |
| Sóng Bạc, Mãnh Hổ, Bão Táp | 32–42 × 4–5 | 2 | thêm bếp, kho thuốc súng, buồng giam |
| Thần Phong, Hoàng Long | 48–54 × 6–7 | 3 | thêm tầng pháo |
| Long Vương | 64 × 8,5 | 4 | hai tầng pháo |
 Lên / xuống / sang tàu đều bằng động tác: nhảy qua lan can, bám mạn trèo lên.
- **Leo trèo tự do:** tường nhà, mái ngói, vách đá, đá lớn, cột; tới mép thì đu qua. Dáng leo tay chân dựng bằng code (IK) trên khung xương sẵn có, động tác đu qua mép lấy từ Quaternius UAL2 (CC0).
- **Trên bờ:** thị trấn cảng có nhà, chợ, dân; đảo hoang có trại hải tặc canh rương, tháp quan sát (leo lên thì bản đồ nhỏ hiện rương và lính), bụi rậm ẩn nấp.
- **Dưới nước:** bơi và lặn ở bất cứ đâu, hơi thở 45 giây. 5 điểm lặn giữa biển (xác tàu đắm, rương, ngọc trai, đàn cá, cá mập) hiện trên hải đồ khi tàu đi ngang qua; cá bơi quanh bờ các đảo.
- **Lính gác:** có tầm nhìn hình nón và nghe tiếng chân; dấu `?` đầy dần thành `!` là bị phát hiện, cả trại sẽ kéo tới. Trên đất liền, thấy xác đồng bọn (12 m, trong tầm mắt) thì chạy tới soát và gọi tên đứng gần. Cùng lúc tối đa 2 tên ra đòn. Vài tên có súng.
- **Áp mạn:** hai tàu khoá vào nhau, bạn và thuỷ thủ nhảy sang đánh; hạ hết thuỷ thủ địch thì được vàng gấp 2,5 lần so với đánh chìm và vá được 25% thân tàu.
- **Chết:** tàu chìm thì dạt về cảng đã ghé gần nhất, mất 20% vàng; gục trên bờ hoặc khi áp mạn thì về lại tàu, mất 10% vàng.

## Chưa có

Xem [ROADMAP.md](ROADMAP.md): đồ hoạ đợt 2 (mô hình người).

## Phát triển

```bash
godot --path . --editor            # mở editor (không bắt buộc)
godot --path .                     # chạy thẳng từ source
tools/build_app.sh install         # xuất .app, ký lại, cài đè vào /Applications
```

Kiểm thử tự động (không cần bấm gì):

```bash
GM_NOSAVE=1 GM_SCENE=auto tools/run.sh 150 /tmp/auto.log --headless   # chạy lướt mọi luồng, in "AUTO OK"
GM_NOSAVE=1 GM_SCENE=battle GM_SHOT=/tmp/b.png tools/run.sh 45 /tmp/b.log -w --resolution 1600x900
```

### Cấu trúc

| File | Việc |
|---|---|
| `scripts/world.gd` | dựng thế giới, chế độ cầm lái / đi bộ, cập bến, lính gác đảo, áp mạn, cửa hàng |
| `scripts/game.gd` | danh mục thuyền, vàng, lưu game |
| `scripts/crew.gd` | thuỷ thủ: vị trí, đường đi giữa các tầng, thuê, nhuệ khí |
| `scripts/navigator.gd` | tìm đường trên biển cho người giữ lái (A*) |
| `scripts/ship_builder.gd` | dựng hình tàu (thân, boong, khoang, cột, dây, buồm) từ bảng thông số |
| `scripts/ship_layout.gd` | bố trí tàu dùng chung cho dựng hình và di chuyển: mặt boong, các tầng, cầu thang, khoang, vách, đường leo, giới hạn camera |
| `scripts/ship.gd`, `cannonball.gd`, `enemy_ai.gd` | tàu, đạn pháo, AI tàu địch |
| `scripts/human.gd` | người: animation, chọn khuôn mặt / tóc / da, thay trang phục lúc đang chơi (`set_outfit`), độ nắm bàn tay, chớp mắt, mấp máy môi, kiếm, súng |
| `scripts/human_outfit.gd` | bảng trang phục: mỗi bộ đồ một mã (kiểu cắt, màu, vải, độ cũ, mũ); quân phục ba nước, ba băng cướp, dân cảng |
| `scripts/human_body.gd` | kho lưới người dựng sẵn (`assets/nguoi/`), bộ xương theo dáng người, vật liệu dùng chung, bảng màu từng người |
| `tools/nguoi/` | bộ công cụ Python dựng người từ dữ liệu CC0: dáng, mặt, tóc, may quần áo, ghép kiểu, xuất cho Godot (thứ tự chạy ở đầu `dung.py`) |
| `scripts/character.gd` | người chơi: đi trên bờ (vật lý), trên boong / khoang / chòi (công thức), leo, đánh, bắn |
| `scripts/fighter.gd` | lính gác và thuỷ thủ do máy điều khiển: tuần tra, phát hiện, đấu kiếm, bắn súng |
| `scripts/island.gd` | địa hình đảo, thị trấn, trại hải tặc, tháp, bụi rậm, rương |
| `scripts/dive_site.gd`, `sealife.gd`, `fish_school.gd`, `shark.gd` | điểm lặn, đàn cá, cá mập |
| `scripts/npc.gd` | dân trên đảo |
| `scripts/hud.gd`, `minimap.gd` | giao diện, hải đồ |
| `scripts/ocean.gd`, `waves.gd`, `shaders/` | mặt biển, sóng, bầu trời, thân tàu, buồm, cờ, lá, cỏ |
| `scripts/mates.gd`, `mate_panel.gd` | thuyền phó: danh sách, sức, mảnh, bảng giao diện |
| `scripts/weapons.gd`, `aim_pose.gd` | danh mục và hình vũ khí, dáng cầm súng hai tay |
| `scripts/arms_rig.gd`, `worn_gear.gd`, `arms_mesh.gd` | chỗ đeo vũ khí (bảng `CARRY` / `GUN_CARRY`: xương + độ lệch), vỏ, bao, dây đeo |
| `scripts/human_act.gd`, `act_pose.gd`, `act_defs.gd` | máy diễn động tác tay theo mốc (IK hai tay chồng lên animation) và bảng các động tác: rút / tra, nạp đạn, mở rương, cạy khoá, nhặt, uống... |
| `scripts/hand_deed.gd`, `chest_act.gd` | việc tay của người chơi (`ch.deed.start(...)`, `ch.deed.pick_lock(...)`), rương có nắp mở |
| `scripts/sword_feel.gd`, `blade_fear.gd` | đà và trọng tâm khi đánh kiếm; dân, lính thấy kiếm trần giữa phố |
| `scripts/tree_mesh.gd`, `grass_field.gd` | cây / dừa / bụi nhìn gần, thảm cỏ quanh camera |
| `scripts/sfx.gd`, `audio/` | âm thanh và nhạc |

Kiểm bố trí tàu (đi tới được mọi khoang của cả 9 thuyền): `godot --headless --path . res://tools/layout_check.tscn` phải in `LAYOUT OK`.

Robot chơi thử ngẫu nhiên (đánh, áp mạn, cập bến, mua bán, săn cá, nhiệm vụ, chết, lưu / tải…), soát các trạng thái luôn phải đúng: `GM_SCENE=soak GM_SEED=1 GM_STEPS=220` (`tools/soak.gd`; chạy `--headless --fixed-fps 20`, muốn thử cả lưu / tải thì đặt `HOME` là thư mục tạm và bỏ `GM_NOSAVE`).

Robot chơi dài theo cốt truyện (~40 phút game, ~4 phút máy): `GM_SCENE=playtest` (`tools/playtest.gd`; chạy `--headless --fixed-fps 30`). Ra khơi, đánh và áp mạn, dò Đảo Rùa, cập Kim Sa / Vọng Hải / Lam Hải, đi bộ đường đất lục địa, Tháp Mỏm Đá, Vòng Đá Ba Gió, trùm, săn, lặn, ngủ, và lưu / nạp lại thật (thoát ra menu, nạp file) khi không có `GM_NOSAVE` (đặt `HOME` là thư mục tạm). Mỗi giây soát: người rơi xuyên đất / bay / kẹt nước, tàu mắc cạn / kẹt, vàng và hàng âm, chết ngoài trận; đếm node (nghi rò rỉ), lỗi SCRIPT ERROR / "previously freed", FPS. Cuối log có `PT BAD` (lỗi) và `PT note` (chỗ robot phải lách). Chạy một phần: `GM_PT_LEGS=start,scout`; gỡ lỗi đường đi bộ: `GM_PT_PROBE="x,z,tx,tz"`.

Kịch bản mới ở 0.54: `quan` (quán rượu, `GM_PART=khop,nguoi,vao,xx,uong,tin,danh,kiem,luu`), `trom` (trộm nhà dân), `hangbien` (hang buôn lậu), `daybien`, `tauhoa` (tàu hoả công, xebec), `canh` (chụp / đo đồ hoạ theo file lệnh `GM_LENH`); `GM_THAT=1` để các kịch bản khác chạy động tác tay thật thay vì xong ngay.

Kịch bản thử: `dinhthu` (dinh thự, lính canh, đồ hiếm), `nhacam` (máy quay trong nhà), `bao` (khung hình đứng trong bão, có cửa sổ), `truyna` (treo thưởng, tha tàu, chiến lợi phẩm, ván cầu; `GM_PART=muc,bien,bo,chienloi,van`), `trau` (mỗi hạng tàu chịu mấy loạt mạn; `GM_TRAU="bắn>bia:phe:cấp:đạn"`), `kho` (kho vũ khí trong phòng thuyền trưởng, phím 1 / 2, mua ở cảng, giá ở căn cứ; `GM_SHIP=a,b`), `lenh` (từng lệnh trên bờ, phục kích; `GM_PART=boi`: bơi về tàu không xuồng), `trangphuc` (tiệm trang phục: mua, chỉ số, lưu; có `GM_SHOT` thì chụp), `leo` (bám tường), `haguc` (kéo lính khỏi mép, lan can, vào bụi; `GM_PART=mep,man,bui`), `tratron` (nấp rơm, trà trộn, móc túi, nghe lén, bám theo; `GM_PART=rom,pho,dam,tui,nghe,theo`), `noidao` (các nơi mới trên đảo, `GM_AT=<id>` để thử riêng), `dondien` (đồn điền; `GM_PART=dung,chia,kho,chuong,cat,giet,luu`), `doantau` (đoàn tàu chở hàng, `GM_PART=tu` để chờ đoàn tự ra), `diemcao` (điểm quan sát), `hatthuyen` (thuỷ thủ hát), `dongtac` (động tác tay, `GM_PART=kiem,sung,linh,ruong,viec,hoi,khoa,danh,deo,pho`; có cửa sổ + `--fixed-fps 60` + `GM_FILM=<thư mục>` thì chụp mỗi 0,1 s từ nhiều phía), `grapple` (móc câu áp mạn hai chiều; `GM_PART=low,high,raid,near`), `stealth`, `mainland`, `shore`, `seabed`, `charge`, `paint`, `bottles`, `wildlife`, `econ` (vàng / giờ từng nguồn), `swimhull`, `sinkstraight`, `cabin`, `hatchdoor`, `gundeck`, `fxshow` (`GM_FXPART=muzzle|hits|boom|big|ball`), `fxbench`, `nations`, `duel` (robot đấu trùm, `GM_DUEL`), `swivel`, `storm`, `home`, `treasure`, `legends`, `fleet`, `h2`, `h1`, `mates`, `combat` (chế độ chiến đấu + khẩu lệnh), `rowback`, `hire`, `arms` (mọi vũ khí), `handling` (đo cảm giác lái), `ai_sail` (tàu địch tự chạy), `helm_cam`, `gfx` (6 góc máy cố định + FPS để so đồ hoạ; `GM_WX=storm` để xem giông), `course` (người lái đi vòng mọi cảng; chạy `--headless --fixed-fps 20` cho nhanh), `morale`, `surrender`, `fire`, `repair` (vá thân tới 40%), `sailtear` (buồm rách / vá buồm), `gunbreak` (pháo hỏng / sửa pháo), `muskets`, `life`, `guns`, `crew`, `decks`, `gangway`, `sail`, `battle`, `port`, `shop`, `map`, `help`, `deck`, `camp`, `board`, `dive`, `parkour`, `hunt`, `fort`, `crowd`, `ambience`, `weapons`, `economy`, `quest`, `story2` (đi hết hồi 2 cốt truyện, in `STORY2 OK`), `weather`, `perf`, `fps` (đo FPS bốn cảnh nặng), `auto` (cuối `scripts/world.gd`); đặt `GM_SHIP=<id thuyền>` để thử với thuyền khác. Xem riêng từng phần: `tools/showcase.tscn` (tàu), `tools/island_view.tscn` (đảo), `tools/human_view.tscn` (người), `tools/audio_check.tscn` (âm thanh).

Lưu ý khi build: tên file bên trong `.app` phải không dấu. Tên có dấu làm chữ ký báo `sealed resource is missing or invalid`; `tools/build_app.sh` đã xử lý bằng cách ghi tên hiển thị vào `Info.plist` rồi ký lại.

## Asset bên ngoài (CC0, riêng phông chữ Alegreya Sans / Alegreya SC theo OFL; giấy phép trong `licenses/`)

- Người và animation: **Quaternius Universal Animation Library** và **Universal Animation Library 2** (bản Standard).
- Thân người, khuôn mặt, da, mắt, tóc, râu, giày: dữ liệu **MakeHuman** (CC0; chỉ dùng dữ liệu, không dùng mã), quần áo và mũ tự may bằng mã trong `tools/nguoi/`, ảnh vải của **Poly Haven**. Nguồn từng món: `licenses/nguoi-SOURCES.md`. (`assets/ubc/` là thân người cũ, không còn dùng.)
- Nhà trong thị trấn: **Quaternius Medieval Village MegaKit**.
- Cây, đá, lều, rào, sạp chợ: **Kenney Nature Kit**, **Kenney Survival Kit**.
- Thùng, rương, tháp, xuồng, cờ: **Kenney Pirate Kit**.
- Texture gỗ, cát, cỏ, đá, tường vôi, gạch, ngói, đá lát, đá xây, đất, mái rơm: **Poly Haven** (CC0; nguồn từng file ở `licenses/polyhaven-SOURCES.md`).
- Giọng hô: **Piper** `vi_VN-vais1000` — dữ liệu VAIS-1000, **CC BY 4.0** (ghi công bắt buộc; ngoại lệ so với quy tắc CC0, xem `licenses/voice-SOURCES.md`).
- Âm thanh và nhạc: OpenGameArt (CC0) và Kenney; từng file ghi ở `licenses/audio-SOURCES.md`.

Thân tàu, cột buồm, dây, khoang, địa hình đảo và mặt biển sinh bằng code trong repo này. Thư mục `assets/kaykit/` (nhân vật đầu to của bản 0.1) không còn dùng.

## Lịch sử bản

- **0.58.0** — sóng và bọt nước không còn lọt vào lòng tàu; áp mạn tàu lớn mỗi lúc chỉ chừng 56 người hai bên đánh nhau, ai ngã thì người dưới hầm lên thay; bảng cảng, thuyền phó, hải đồ đang mở tự đổi theo số liệu.
- **0.60.0** — hoàn thiện cái đã có. Người trên tàu không đi xuyên nhau, không giẫm lên xác; xà buồm hai tàu áp mạn không cắt nhau. Hơn hai chục động tác của người chơi làm lại cho hợp lý (hạ gục lén, ném dao, thổi tiêu, băng bó, ống nhòm, bơi, chết lúc đang leo hay đang nhảy). Dinh thự ở Chu Sa và Vành Ngọc, máy quay trên lầu, nấp trên cát, dân và lính phản ứng với chuyện xảy ra quanh mình. Tàu máy biết nhìn đường, tự thoát cạn, không bắn qua đồng minh; cú đâm tính theo khối lượng, tốc độ và vỏ tàu; ba trùm báo trước cú nguy hiểm. Trận áp mạn đông người nhanh hơn.
- **0.60.1** — sửa lỗi bờ đất ruộng muối chặn người đi bộ như tường (Làng Ruộng Muối và ruộng muối trên hai đảo).
- **0.61.0** — tám đảo mới lấp vùng biển trống: Đảo Vách Gió (vòng đá đứng, tu viện đổ, trạm cá voi) và Đảo Vườn Nho (nhà truyền giáo, trang trại nho, hầm rượu, cối xay) có cảng; sáu đảo nhỏ mỗi đảo một nét riêng. Vào dinh thự mượt hơn chừng 5 FPS. Áp mạn thuyền nhỏ không còn cảnh hai bên đứng nhìn nhau.
- **0.59.0** — theo góp ý sau 0.58.0. Nhà dân to hơn, nhà giàu là dinh thự nhiều phòng có lính canh, trộm được đồ huyền thoại và tin về kho báu; trong nhà màn hình hết giật. Nhiều sao thì bị treo thưởng, ai cũng săn; tha tàu hoàng gia đi loan tin để giảm sao. Tàu chịu đạn lâu hơn, thưởng sau trận tính theo cỡ tàu, tù binh trên biển bước ván cầu. Hải đồ mới có mây che, phóng to thu nhỏ, sổ bí mật. Đổi vũ khí ở kho trong phòng thuyền trưởng; bánh xe tám lệnh cho lính trên bờ. Động tác leo thang, khom bắn, cá chết làm lại. Hơn trăm tiếng mới, 17 bài nhạc mới. Hết khựng lần đầu gặp vòi rồng, sóng độc; cửa nhà không còn kẹt.
- **0.57.0** — hết khựng khi tàu địch lại gần và khi viện binh lên boong; đồ hoạ Cao nhanh hơn chừng 20%.
- **0.56.2** — thuỷ thủ đi vòng gờ gỗ miệng hầm chứ không giẫm lên; không còn ai đứng trạm chắn ngay miệng cầu thang.
- **0.56.1** — sửa va chạm lúc áp mạn: xác nằm không chồng lên nhau, người né cả chân tay xác, chân không xuyên gỗ miệng hầm; hết cảnh cả đám chạy tại chỗ ở chân cột buồm; thuỷ thủ bị chắn trong lối hẹp biết xin đường.
- **0.56** — đồn điền, đoàn tàu hàng, điểm quan sát:
  bốn đồn điền có nhà kho khoá (móc chìa quản kho, cắt dây chuông, khuân hàng, báo động thì viện binh kéo tới); đoàn tàu hàng có hộ tống đi thẳng về cảng; leo tháp, hải đăng, cột buồm thì đảo trong tầm nhìn hiện trên hải đồ; thuỷ thủ hát lúc biển yên; lính trên đất biết đi vòng qua hàng rào; người bưng đồ trong quán hết đứng khựng giữa đường.
- **0.55** — lén lút trên phố, đảo dày hơn:
  - Phố và trại: chui vào đống rơm, kéo lính vào rơm, huýt sáo gọi lính tới; đi lẫn giữa dân thì lính khó nhận ra; móc túi; đứng gần nghe lén; hợp đồng bám theo người đưa tin.
  - Hạ gục: bám dưới mép vách kéo lính ngã xuống, bám lan can tàu địch kéo thuỷ thủ xuống biển, cúi trong bụi kéo lính vào.
  - 16 nơi mới trên đảo (làng, cối xay gió, nhà nguyện hoang, trại đốn gỗ, vườn cam, lò gốm, ruộng muối), 3 nơi ven đường trên lục địa.
  - Tiệm trang phục ở bảng cảng: 14 bộ, 5 bậc, mỗi bộ tăng một chỉ số.
  - Sửa: bám tường treo cứng; áp mạn tàu lớn giằng co 5 đến 8 phút; thuỷ thủ kẹt vì đồng đội đứng chắn, bị nhấc qua miệng hầm; tàu mới hiện ra trước họng súng kẻ vừa bắn chìm mình; bọt nước rời khỏi mạn tàu.
- **0.54** — đồ hoạ như ngoài đời, đợt 1:
  - **Cảnh:** ánh sáng, mây, sóng, cây, cỏ, đất, đá làm lại bằng ảnh quét; nhà cửa năm kiểu thuộc địa (vữa, khung gỗ, gạch, ván, đá), đường đá cuội, đồ vật trên phố; gỗ và buồm tàu có vết dùng.
  - **Người:** hình người, mặt, tóc, vải thật; quân phục riêng cho lính ba nước và băng cướp; bỏ loé trắng khi trúng đòn.
  - **Động tác:** kiếm đeo hông hoặc lưng, bấm R mới rút; bắn xong nạp đạn từng bước; mở rương, cạy khoá bằng hai tay.
  - **Tàu:** thêm 10 loại (có tàu hoả công, tàu chở súng cối, xebec có mái chèo); tàu cướp biển boong bừa bộn, màu tối.
  - **Trộm nhà dân:** cạy cửa hoặc trèo cửa sổ vào lấy đồ, chủ nhà có thể thức giấc.
  - **Đáy biển:** san hô, tảo, đá, xác tàu, tàn tích dày hơn; 3 hang buôn lậu có lối vào dưới nước và túi khí.
  - **Quán rượu vào được:** gieo xúc xắc, uống rượu, ẩu đả, nghe lỏm tin.
- **0.49 – 0.53** — xem các giai đoạn AA đến AH trong [ROADMAP.md](ROADMAP.md).
- **0.46** — làm mượt cái đã có: người trên boong giữ thăng bằng khi tàu lắc; bơi gấp tốn sức, rơi trên 8 m thì ngã, lao xuống biển nước bắn tung; phố bến đảo cảng có người; chữ hải đồ không đè biểu tượng; mở game có màn chờ và dựng đảo nhanh hơn ~1,8 giây; đứng sát pháo quay ra mạn thì F đứng pháo; lính bị chắn không chạy tại chỗ. 0.47.3: hết đứng hình khi đổ bộ (dò đường có trần thời gian, trận ~110 người từ ~11 lên ~53 FPS); người sống đi qua xác được.
- **0.48** — vùng bản đồ hình chữ nhật (35 × 27 km), đảo trở lại dáng tự nhiên; Băng Hải ở cực bắc (đảo tuyết, mặt biển đóng băng đi bộ được, tuyết rơi); hải đồ có nút ẩn / hiện từng lớp; chỉ leo được chỗ có chỗ bám (thang mạn tàu, thang nhà, vách đá), không đu lên đồ thấp.
- **0.45** — chơi thật hơn:
  - **Người:** máu chỉ tự hồi tới 40%, còn lại dùng băng / thuốc (phím 4), ăn hoặc ngủ; vết thương hiện trên người; thể lực (chạy, chém, lăn, nhảy tốn sức); lịch giả định từ 1/3/1716.
  - **Săn cá:** xuồng săn gỗ, cá mập và cá voi dựng lại, mở đầu bằng cảnh đứng mũi xuồng cầm lao, giữ chuột gồng lao; chỉ tàu từ Én Biển trở lên mang được xuồng.
  - **Tàu:** hai tay cầm vành bánh lái; đi tới sát mũi và đuôi; bấm F xuống / lên hầm bằng cảnh phim bước từng bậc.
  - **Biển:** giông làm tàu lắc cả bốn chiều, tàu nhỏ lắc mạnh hơn; sóng đập mạn; giông đêm vẫn thấy boong.
  - **Áp mạn:** tàu địch mạnh theo vùng biển, không theo tàu mình; trèo lên hoặc đu xuống theo độ cao boong; lính hai bên đánh qua lại theo đợt; tàu địch cháy rồi mới nổ, nổ lan sát thương.
  - **Bản đồ:** đảo hình chữ nhật, rộng hơn, thêm 6 đảo; hợp đồng ghi cỡ tàu mục tiêu.
  - Soát đồ vật / người / xác xuyên nhau; bỏ hiệu ứng tiền bay.
- **0.44** — động tác chân thật: nhịp chân khớp tốc độ (hết trượt chân), đi lùi khi ngắm, combo chém ba nhát, lính biết đỡ đòn và chém đúng nhịp, ngã vì sức nổ rồi bò dậy, ngủ dậy lồm cồm, động tác ném. Màn hình gọn hơn: điều khiển và nhiệm vụ nằm trong menu Esc.
- **0.43** — đồ lén lút: ống thổi tiêu (tiêu ngủ, tiêu cuồng), đạn khói, dao ném; súng bắn đuổi và mũi húc hiện trên tàu; thuỷ thủ kẹt đồ đạc thì tự tìm đường vòng.
- **0.42** — Sửa lỗi chơi thử (đi xuyên người, rời lái vẫn đánh và tự bắn pháo); cảnh quay đầu hàng và xử lý tàu địch; xạ thủ trên cột buồm; pháo cối hiện trên boong; hiệu ứng trúng đòn, đạn rơi nước, khói lửa; làm lại toàn bộ giao diện (`H` mở bảng điều khiển, bỏ thanh máu nổi); thuỷ thủ câu cá sát mạn; bớt đường đi vòng tới lui quanh miệng hầm.
- **0.41** — Đồi Chè có lối đi giữa các luống; Bạch Cốt chỉ ra khi lại gần hang 1100 m (đường tới Tháp Mỏm Đá đỡ bị chặn); lao từ trên cao xuống hạ gục; huýt sáo dụ lính (T); lính phát hiện xác đồng bọn.
- **0.40** — giấc ngủ trên tàu không đứng lại khi mở bảng tạm dừng đúng lúc màn tối; robot chơi thử đi vòng vật cản; cả bộ 90 kịch bản sạch.
- **0.39** — đảo biển có rừng mọc thành cụm, bụi dưới tán và cọ mọc nhóm dọc bờ (nhìn từ biển bớt cảnh cây lẻ).
- **0.38** — robot chơi thử dài (GM_SCENE=playtest) tìm và sửa 7 lỗi: tàu lớn kẹt đầu cầu tàu khi rời bến, thang mạn thả trúng chân dây buồm, "Cầm lái" bị che, kẹt cứng cạnh luống chè, thú húc người đang leo cao, dân đi lọt vào nhà, trùm tự nổ thùng thuốc thì không tính công.
- **0.37** — quần áo rộng như vải thật (áo rủ thẳng, quần ống rộng, áo bà ba cho nữ), nón lá có nan tre và quai, giày mũi tròn.
- **0.36** — đường đất / sân làng lục địa dùng ảnh đất thật; bọt sát mạn tàu mảnh, loang tự nhiên.
- **0.35** — đêm thấy được mặt biển dưới trăng (có vệt trăng), hoàng hôn hết lốm đốm; đống củi ra màu gỗ.
- **0.34** — nhanh hơn ~25% ở thị trấn: Cài đặt có "Khử răng cưa" — MetalFX (mặc định: dựng 85% rồi phóng lên, khử răng cưa theo thời gian) hoặc MSAA (nét nhất, nặng như cũ); kịch bản fps đo trung bình mọi khung.
- **0.33** — người có da, mặt, mắt, tóc, râu (Quaternius Universal Base Characters, CC0), có dân nữ; cốt truyện hồi 2 "Người Sóng Đá" (8 bước qua Kim Sa, Vọng Hải, ba công trình cổ, trùm Sương Ma); luống chè thành bụi lá; súng quay chọn đúng súng gần nhất.
- **0.32** — đồ hoạ chân thật hơn: ánh sáng ACES + bóng mềm, sương tán xạ, biển phản chiếu trời / nước ven bờ trong / sóng bạc đầu / vệt sau đuôi tàu; vật liệu ảnh chụp cho công trình trên bờ; kiến trúc riêng từng nơi (lò rồng, chùa hai tầng mái, đình, gác chuông + tường thành Vọng Hải, ruộng muối); chạy thử không chiếm màn hình.
- **0.31** — thế giới rộng hơn (bán kính 9,5 km, thêm đảo, 4 cảng mới), lục địa có thêm 2 thành phố và 3 làng nối bằng đường đất, 7 công trình cổ có câu đố; nhãn hải đồ không còn đè nhau.
- **0.30** — bản tiếng Anh đầy đủ + giọng hô tiếng Anh (chọn trong cài đặt); cửa hầm kiểu tàu buồm, khoang dưới giống tàu chiến thế kỷ 18; thuỷ thủ vá thân tàu (tới 40%) bằng gỗ + sắt, buồm rách làm chậm tàu và vá bằng vải, pháo bị bắn hỏng sửa bằng sắt hoặc ở xưởng cảng.
- **0.29** — lục địa Đông Lam và thủ phủ Lam Hải; công trình trên bờ, đáy biển, đồ đạc đảo bớt khối; gài thuốc nổ lên tàu địch; trang trí tàu; chai thư; săn thú trên đảo; cân bằng lại kinh tế theo mô hình vàng / giờ.
- **0.28** — bơi / lặn không xuyên thân tàu, tàu chìm thẳng; mảnh gỗ văng, lửa phụt nòng, vụ nổ có sóng xung kích và rung màn hình; khoang thuyền trưởng, cửa hầm, pháo sau mọi lỗ pháo tầng dưới.
- **0.27** — ba quốc gia và ba băng hải tặc, tàu máy tự đánh nhau, lãnh hải trên hải đồ, thùng hàng trôi; cân bằng lại chiến hạm huyền thoại.
- **0.26** — súng quay ở lan can.
- **0.25** — vòi rồng và sóng độc trong giông.
- **0.24** — căn cứ trên Đảo Mỏ Neo.
- **0.23** — bản đồ kho báu.
- **0.22** — ba chiến hạm huyền thoại.
- **0.21** — hạm đội: gửi tàu chiếm được đi chuyến.
- **0.20** — đạn xích, đạn nặng, thùng thuốc nổ.
- **0.19** — nấp tránh đạn, ống nhòm, chọn chiến lợi phẩm sau khi chiếm tàu.
- **0.18** — thuyền phó: 16 người có độ hiếm, lái thay, cộng sức, nâng cấp, mảnh, tàu tướng để săn.
- **0.17** — chế độ chiến đấu (V) với chuông báo; chỉ khi chiến đấu mới bắn được pháo; khẩu lệnh hô; thuỷ thủ đông thêm 30%, không còn tên.
- **0.16** — sửa lỗi tìm được khi cho robot chơi thử: tàu chìm / được đón về lúc đang săn cá thì kẹt ở chế độ săn; thuê thêm thuỷ thủ thiếu người trên chòi; camera lắc sau khi đổi tàu hay đi nhanh. Thêm nhắc giảm tốc khi tới cảng / bãi săn; đá ven bờ ra đá thật.
- **0.15** — lái tàu có quán tính, góc nhìn rộng khi bấm quá nấc buồm; sửa dáng cầm súng; thêm dao, rìu, kiếm dài, súng loe, súng trường; bản đồ nhỏ hình tròn góc trên trái.
- **0.14** — đồ hoạ: texture ảnh chụp, bầu trời có mây, mặt biển và thân tàu chân thật hơn, cây và thảm cỏ mới, gỗ / sắt trên tàu phân biệt, mưa và bóng buồm hết giả.
- **0.13** — nhuệ khí thuỷ thủ và phát rượu ở bếp; đặt điểm đến trên hải đồ cho người lái; thuê người ở quán rượu; sửa lỗi: tàu thiếu người không dập lửa, tàu chìm sau khi kẻ bắn biến mất thì không hồi sinh, bảng cảng mất tab khi neo tàu xa.
- **0.12** — chỉ ngồi khi có ghế thật; đấu súng giữa hai tàu, áp mạn chia nhóm và địch nhảy sang; cháy, thủng, kho thuốc súng nổ; địch đầu hàng, buồng giam, tù binh.
- **0.11** — sinh hoạt trên tàu lúc biển yên, báo động thì về vị trí; mỗi thuỷ thủ một bộ đồ.
- **0.10** — pháo nạp từng khẩu bởi tổ hai người, tổ chạy sang mạn đang cần; đạn giết người và làm hỏng pháo; tàu địch có đủ người thật khi lại gần; áp mạn dùng chính người trên tàu địch, người dưới boong chạy lên đánh.
- **0.9** — thuỷ thủ thật: mỗi người một vị trí, đi lại giữa các tầng, kéo buồm, giữ lái khi bạn rời bánh lái, thế chỗ người chết, thuê ở cảng; bỏ hai thanh nạp pháo; nhẹ máy khi đông người.
- **0.8** — đi bộ cầu thang xuống từng tầng (bỏ góc nhìn thứ nhất); số tầng và khoang theo cỡ tàu; thân tàu cao và to hơn; thang mạn ở cảng; ngủ trong cabin, kiểm kho.
- **0.7** — săn cá lớn bằng xuồng và lao móc; tối ưu hiệu năng đợt 1; bảng phím theo chế độ, gợi ý lần đầu.
- **0.6** — bản đồ lớn gấp đôi (16 đảo: 2 cảng mới, núi lửa, phế tích, hang, rạn đá ngầm, 4 điểm lặn mới); pháo đài bắn sập tháp rồi đổ bộ chiếm; đám đông và lính tuần trong thị trấn; âm thanh môi trường và nhạc theo vùng.
- **0.5** — đu dây sang tàu, chạy lên tường, nhảy xa, leo mũi / đuôi tàu; ngắm pháo bằng tay, súng mũi, pháo cối, húc; nhiệm vụ, ngày đêm, thời tiết, truy nã, đi nhanh; tài nguyên, chợ, nâng cấp; màn hình bắt đầu, cài đặt, 3 ô lưu; phong cách hình ảnh thống nhất; biển sâu sống động hơn.
- **0.4** — leo trèo tự do, lên / sang tàu bằng động tác.
- **0.3** — bơi lặn, điểm lặn xác tàu đắm, cá, cá mập.
- **0.2** — nhân vật người thật, tàu chi tiết, đi trên boong, leo cột buồm, khoang dưới, lén lút, đấu kiếm, súng kíp, trại hải tặc, tháp quan sát, áp mạn.
- **0.1** — biển, hải chiến, cảng, 6 thuyền mua được, lên đảo đi bộ.
- **0.47** — đổ bộ lính hai bên dai hơn, quân mình áp đảo thì địch mất nhuệ khí và đầu hàng sớm; xuồng nằm giữa boong (tàu lớn hai chiếc); neo sát bờ thì chèo xuồng lên, mang thuỷ thủ theo đánh trên bộ; tàu địch đã chiếm chỉ nổ khi mình lái ra xa.
