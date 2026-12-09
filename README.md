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

| Game | Module trong hub v2.0.0 |
| --- | --- |
| +1 Samurai Adventure | v1.3.0 |
| Steal a Superpower! | v0.2.0 |

- [Hub mới nhất / toàn bộ Lua để copy](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/loader.lua)
- [Hub v2.0.0 cố định](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v2.0.0/main.lua)
- [Danh sách version](roblox/hub/versions.json)

`loader.lua` là bundle đầy đủ, chứa các module đã pin version; không tải thêm script riêng cho từng game. **Tải lại** nạp lại module trong bundle hiện tại. Chạy lại dòng loader để lấy hub mới nhất đã phát hành.

Tự nhận diện diễn ra khi script chạy. Mỗi phiên Roblox mới cần chạy lại cùng loader, hoặc dùng Auto Execute nếu executor của bạn hỗ trợ. Hub v2 có một giao diện chung, tìm kiếm theo tên/nhóm, Yêu thích riêng từng game, mô tả và trạng thái tính năng. **Dừng tất cả** tắt automation và nhả input/effect nhưng giữ bảng mở; **Tải lại** khởi tạo module mới với các công tắc OFF. **−** thu gọn thành nút RH; **×** dừng module và đóng hub. Tab **Trạng thái** có capability, số liệu và Copy log. Yêu thích và nút mở popup đã lưu được giữ trong cùng phiên executor; không giữ công tắc ON. Các bản hiện tại đã qua 37 kiểm tra repo và 20 tình huống Lua/WASM, chưa được kiểm chứng trực tiếp trong Roblox/Delta.

## Roblox Hub Simulator — chạy trên trình duyệt

[Mở simulator](https://philngt.github.io/artifacts/roblox/simulator/)

Simulator chạy bundle hub thật trong Lua 5.4 WebAssembly trên trình duyệt. Chọn Samurai, Steal a Superpower hoặc game chưa hỗ trợ, bấm Run Hub, rồi thao tác trực tiếp trên GUI, chỉnh dữ kiện game và tiến thời gian. Không cần cài Python, Lua hay Docker.

Nút Run tests chạy 20 kịch bản trong các worker độc lập. Xuất báo cáo JSON để lưu phiên; Replay kiểm tra đúng hash bundle và trạng thái cuối trước khi thay phiên hiện tại. Các file runtime được phục vụ cùng trang, không dùng CDN hoặc API Python.

Simulator v1.2.0 hỗ trợ nhập tìm kiếm, focus/bàn phím, kéo/cuộn/cảm ứng và replay thao tác trên GUI Lua thật. Bố cục hub đã kiểm tra ở màn hình dọc 390px và viewport ngang cao 320px.

Gói tĩnh nằm tại `roblox/simulator/`; `assets/build.json` ghi commit source, phiên bản và checksum. GitHub Pages được xuất bản bằng workflow **Deploy simulator to GitHub Pages** sau khi kiểm tra gói. URL có hiệu lực sau lần deployment thành công.

Kết quả mô phỏng chỉ áp dụng cho fixture cục bộ, không xác nhận hành vi của game server Roblox hoặc Delta thật.
