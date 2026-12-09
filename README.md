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

| Game | Module trong hub v1.0.0 |
| --- | --- |
| +1 Samurai Adventure | v1.2.0 |
| Steal a Superpower! | v0.1.0 |

- [Hub mới nhất / toàn bộ Lua để copy](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/loader.lua)
- [Hub v1.0.0 cố định](https://raw.githubusercontent.com/philngt/artifacts/main/roblox/hub/versions/v1.0.0/main.lua)
- [Danh sách version](roblox/hub/versions.json)

`loader.lua` là bundle đầy đủ, chứa các module đã pin version; không tải thêm script riêng cho từng game. `Reload` nạp lại module trong bundle hiện tại. Chạy lại dòng loader để lấy hub mới nhất đã phát hành.

Tự nhận diện diễn ra khi script chạy. Mỗi phiên Roblox mới cần chạy lại cùng loader, hoặc dùng Auto Execute nếu executor của bạn hỗ trợ. `Tools` ẩn/hiện giao diện; `Stop` dừng module; `X` dừng module và đóng hub. Các bản hiện tại đã kiểm tra bằng mock, chưa được kiểm chứng trực tiếp trong Roblox/Delta.
