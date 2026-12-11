# Artifacts

Public distribution repository for explicitly published build artifacts.

Projects use independent namespaces. Versioned files are immutable; `latest` is a convenience pointer to the current published version. Raw URLs use `https://raw.githubusercontent.com/philngt/artifacts/main/` followed by the artifact path.

Do not commit credentials, private configuration, or unrelated source files.

## Roblox Hub — copy into Delta

Vào game, mở trình soạn thảo script của Delta, dán dòng này rồi **Execute**:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/philngt/artifacts/main/roblox/loader.lua"))()
```

Lưu thành **Roblox Hub** để dùng chung cho các game được hỗ trợ. Hub tự đọc PlaceId và mở đúng bộ công cụ; các chế độ tự động bắt đầu **OFF** để bạn bật khi cần. Nếu game chưa có trong registry, hub hiển thị ID để chẩn đoán.

| Game | Module trong hub v2.3.2 |
| --- | --- |
| +1 Samurai Adventure | v1.6.2 |
| Steal a Superpower! | v0.2.0 |

- [Hub mới nhất / toàn bộ Lua để copy](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/loader.lua)
- [Hub v2.3.2 cố định](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.3.2/main.lua)
- [Hub v2.3.1 với Samurai v1.6.1](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.3.1/main.lua)
- [Hub v2.3.0 với Samurai v1.6.0](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.3.0/main.lua)
- [Hub v2.2.2 với Samurai v1.5.2](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.2.2/main.lua)
- [Hub v2.2.1 với Samurai v1.5.1](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.2.1/main.lua)
- [Hub v2.2.0 với Samurai v1.5.0](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.2.0/main.lua)
- [Hub v2.1.1 với Samurai v1.4.1](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.1.1/main.lua)
- [Hub v2.1.0 với Samurai v1.4.0](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.1.0/main.lua)
- [Danh sách version](roblox/hub/versions.json)

`loader.lua` là bundle đầy đủ, chứa các module đã pin version; không tải thêm script riêng cho từng game. **Tải lại** nạp lại module trong bundle hiện tại. Chạy lại dòng loader để lấy hub mới nhất đã phát hành.

Tự nhận diện diễn ra khi script chạy. Mỗi phiên Roblox mới cần chạy lại cùng loader, hoặc dùng Auto Execute nếu executor của bạn hỗ trợ. Hub v2 có một giao diện chung, tìm kiếm theo tên/nhóm, Yêu thích riêng từng game, mô tả và trạng thái tính năng. **Dừng tất cả** tắt automation, ghi log thao tác và nhả input/effect nhưng giữ module. **Tải lại** khởi tạo module mới với automation OFF; Samurai bật lại ghi log thụ động theo mặc định. **−** thu gọn thành icon tròn **◈** 52 px: kéo để di chuyển, chạm để mở lại, chấm xanh khi có automation đang bật. **×** dừng module và đóng hub. Tab **Trạng thái** có capability, số liệu và Copy log. Yêu thích và hồ sơ nút mở popup đã học được giữ trong cùng phiên executor; không giữ automation ON. Các bản hiện tại được kiểm tra bằng fixture native và Lua/WASM, chưa được kiểm chứng trực tiếp trong Roblox/Delta.

### Auto Farm khi Samurai kẹt ở một map

1. Bật **Auto Fight** trong game, sau đó bật **Công cụ → Auto Farm** trong hub. Có thể thu gọn hub thành icon.
2. Khi Auto Fight ON liên tục **60 giây** trên cùng map, hub ưu tiên **Join** trong bảng **Boss Fight**. Nếu bảng vắng mặt, hub có thể dùng nút **Join** của sự kiện đang diễn ra trên HUD. Dù cả hai nút cùng hiện, hub chỉ bấm một lần. Đồng hồ đếm ngược, thanh máu boss đứng riêng và nút có giá đều không kích hoạt Join.
3. Sau khi bấm Join trên giao diện Samurai, hub có tối đa **30 giây** để xác nhận nút **Leave** ở góc trên bên phải, kể cả khi nút nằm sát mép màn hình. Hub bấm một lần khi nút sẵn sàng và ổn định **1,5 giây**.
4. Hub chờ giao diện boss đóng và Auto Fight hiện lại ổn định. Nếu Auto Fight đang OFF, hub bật lại rồi kiểm tra ON. Mỗi bước về Home và xác nhận Auto Fight ON có tối đa **12 giây**.

Nếu game ẩn tên map, hub theo dõi vùng di chuyển của nhân vật. Chạy qua lại đánh quái trong vùng có đường chéo tối đa **180 studs** vẫn có thể được tính là kẹt map. Tắt Auto Farm nếu bạn muốn ở lâu tại một map hoặc tự đánh boss.

Nếu đã vào trận nhưng Auto Farm báo `join-timeout`, hub chưa xác nhận được nút Leave để rời trận. Nếu thấy `leave-timeout`, hub đã thử bấm Leave và đang thiếu dấu hiệu về Home. Giữ **Record events** bật rồi chọn **Copy event report** trước khi tải lại hub. Trong `state.farm.lastInvite`, xem `reason` để biết kết quả xử lý lời mời và `leaveCheck` để kiểm tra bước nhận diện Leave. Báo cáo không ghi tọa độ.

### Anti-AFK trong Samurai

Bật **Anti-AFK** trong **Công cụ**. Hub thử gửi thao tác ảo mỗi **75 giây** và dùng sự kiện `Player.Idled` làm dự phòng. Thu gọn hub vẫn giữ lịch chạy. Kiểm tra số lần gửi và thời gian từ lần gần nhất trong **Trạng thái**, **Copy log** hoặc **Copy event report**.

Trên UGPhone, giữ Roblox chạy trong máy ảo. Roblox có thể vẫn ngắt phiên dù số lần gửi tăng. Hub không tự kết nối lại.

### Thiết lập Auto Rebirth và Auto Open 3 trong Samurai

- Mở popup trứng, bật **Auto Open 3**, rồi thu gọn hub nếu muốn. Module bấm đúng nút **Open 3** cách nhau ít nhất **1,5 giây**, chờ 6 giây sau lỗi gọi nút và tạm ngừng khi nút hoặc popup chưa sẵn sàng. Module bỏ qua Open 1, Auto và mua Luck.
- Bật **Auto Rebirth** để tự mở popup khi hub nhận diện đúng nút con `SamuraiHud/Left/Rebirth/Reach` hoặc có nút đã lưu hợp lệ. Module kiểm tra Level hiện tại và yêu cầu trên popup trước khi bấm xác nhận. Giới hạn ghi nhận tăng từ 512 lên 4.096 nút đang hiển thị. Auto Rebirth vẫn có thể dùng đường dẫn đã nhận diện khi ghi nhận bị tắt hoặc vượt giới hạn.
- Chọn **Thiết lập Auto Rebirth** để được hướng dẫn từng bước. Nếu bật Auto Rebirth khi chưa xác định được nút mở, hub cũng bắt đầu hướng dẫn và giữ automation OFF. Bảng hub lớn tự ẩn, thay bằng bảng hướng dẫn nhỏ có thể kéo để nhường chỗ cho icon trong game.
- **Record events (ghi log thao tác)** bật mặc định. Nếu popup Rebirth đang mở, đóng nó theo hướng dẫn rồi bấm icon Rebirth của game bình thường một lần. Recorder chỉ học khi có click thật và popup duy nhất với Level đọc được. Recorder đã OFF thì cần chọn **Bật ghi nhận** hoặc **Chọn thủ công**; hub không tự bật lại.
- Nếu cần thủ công, chọn **Chọn thủ công**, chạm icon menu và **Lưu icon này** ngay trên bảng nhỏ. Có thể chọn lại/hủy; thao tác chọn không chủ ý kích hoạt nút game. Một binding lưu thủ công chưa xác nhận callback hoạt động.
- Khi đã có nút mở, chọn **Bật Auto Rebirth**, rồi **Xong** để giữ hub thành icon. Hủy luồng dang dở dọn bước chọn/theo dõi và trở về hub. Nút đã nhận diện rõ hoặc binding hợp lệ vẫn có thể bật trực tiếp bằng công tắc.
- **Copy event report** xuất JSON gồm sự kiện và bằng chứng nhận diện. **Clear event log** xóa log; **Clear binding** (`clear-opener`) xóa hồ sơ. Log giữ tối đa 100 sự kiện trên thiết bị, không ghi nội dung ô nhập/chat và không gửi ra mạng.
- Sau **Dừng tất cả**, bật lại ghi log nếu muốn tiếp tục học. Các nút chọn/lưu thủ công vẫn có như phương án nâng cao.

**Bản vá v2.1.1 / Samurai v1.4.1** sửa lỗi nhãn Rebirth ở menu bị coi là popup đã mở. Recorder ghi trạng thái nút trước click để không học nhầm popup có sẵn, kể cả khi level của popup chỉ đọc được sau thao tác. Auto Rebirth ghi nhớ đường dẫn nút xác nhận đã kiểm tra để phân biệt popup đang chờ level với nhãn menu. Báo cáo từ chối học có ngữ cảnh nút được bấm, thời điểm kiểm tra và bằng chứng popup cụ thể; `popup-already-open` và `confirmation-already-visible` cho biết hai trường hợp khác nhau. Nếu popup Rebirth đang mở, đóng rồi mở lại bình thường để recorder quan sát đầy đủ thao tác.

Một callback chạy xong không chứng minh game server đã mở trứng hoặc Rebirth; log phân biệt lần gọi với thay đổi GUI quan sát được.

## Roblox Hub Simulator — chạy trên trình duyệt

[Mở simulator](https://philngt.github.io/artifacts/roblox/simulator/)

Simulator chạy bundle hub thật trong Lua 5.4 WebAssembly trên trình duyệt. Chọn Samurai, Steal a Superpower hoặc game chưa hỗ trợ, bấm Run Hub, rồi thao tác trực tiếp trên GUI, chỉnh dữ kiện game và tiến thời gian. Không cần cài Python, Lua hay Docker.

Nút Run tests chạy các kịch bản trong worker độc lập, gồm Auto Farm khi kẹt map và khi map vẫn thay đổi, Anti-AFK, hướng dẫn thiết lập, tự học Rebirth, ghi log và Auto Open 3. Xuất báo cáo JSON để lưu phiên; Replay kiểm tra đúng hash bundle và trạng thái cuối trước khi thay phiên hiện tại. Các file runtime được phục vụ cùng trang, không dùng CDN hoặc API Python.

Simulator v1.5.2 đi kèm Hub v2.3.2 và Samurai v1.6.2. Để thử nút Leave trên di động, chọn **Samurai · Leave sát mép trên màn hình** hoặc **Samurai · Leave hiện sau 14 giây** trong **Auto Farm · World Boss**, bấm **Run Hub**, bật **Auto Farm**, bấm **+60 giây** ba lần, **Tạo lời mời** rồi **+60 giây**. Kết quả mong đợi là `Home · Auto Fight On` với `Join 1 · Leave 1 · Bật lại 1`. Với **Đồng hồ boss và nút Join khác** hoặc **Đổi map mỗi 30 giây**, cả ba bộ đếm phải giữ ở 0.

Các fixture khác có icon không rõ tên, popup tạo trễ, hai mục tiêu, popup không liên quan và popup trứng với trạng thái sẵn sàng/bận/vô hiệu hóa. Simulator hỗ trợ nhập tìm kiếm, focus/bàn phím, kéo/cuộn/cảm ứng và replay thao tác trên GUI Lua thật. Có viewport dọc 390px và viewport ngang cao 320px để kiểm tra bảng hướng dẫn, thao tác chạm và phần game còn truy cập được.

Gói tĩnh nằm tại `roblox/simulator/`; `assets/build.json` ghi commit source, phiên bản và checksum. GitHub Pages được xuất bản bằng workflow **Deploy simulator to GitHub Pages** sau khi kiểm tra gói. URL có hiệu lực sau lần deployment thành công.

Kết quả mô phỏng chỉ áp dụng cho fixture cục bộ, không xác nhận hành vi của game server Roblox hoặc Delta thật.
