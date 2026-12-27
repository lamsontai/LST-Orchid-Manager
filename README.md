# LST ORCHID MANAGER (V1.0)

Ứng dụng Android quản lý bộ sưu tập hoa lan cá nhân (Flutter + SQLite + Google Drive API + Google Sheets API + QR Code / Barcode + GitHub Actions).

## Tính năng chính trong phiên bản V1.0
- **Dashboard trực quan (tông Xanh lá - Trắng):** Thống kê tổng số cây, số giống, số chậu, cây đang có hoa, đang phát triển, chưa có ảnh; tìm kiếm nhanh và đồng bộ Drive ngay trên màn hình chính.
- **Quản lý cây lan độc lập theo mã cây & mã chậu:** Tự động tạo mã cây `ORC-000001` bất biến, quản lý mã chậu (`CH-001`) độc lập, chụp ảnh hoặc chọn nhiều ảnh từ thư viện kèm nén ảnh tự động.
- **Danh sách & Lưới ảnh:** Tìm kiếm theo mã cây / tên lan / mã chậu / vị trí; lọc theo tình trạng và màu hoa; sắp xếp theo ngày sở hữu, tên cây hoặc thời gian cập nhật.
- **Chi tiết cây lan & Lịch sử chăm sóc:** Album ảnh zoom toàn màn hình, chọn ảnh đại diện, ghi nhận lịch sử tưới nước, bón phân, thay chậu, xử lý sâu bệnh, ra hoa.
- **QR Code & Barcode Code 128:** Tự động tạo mã QR gọn nhẹ (chỉ chứa `ORC-XXXXXX`), xuất ảnh PNG, in tem nhãn theo nhiều kích thước (50x30mm, 60x40mm, 80x50mm, khổ A4), quét camera truy xuất tức thì.
- **Offline-First & Đồng bộ 2 chiều Google Drive / Google Sheets:** Lưu dữ liệu cục bộ bằng SQLite, hàng đợi đồng bộ khi mất mạng, tự tạo thư mục `LST_ORCHID_MANAGER` trên Drive cá nhân, chống ghi đè dữ liệu mới và xuất file Excel (`.xlsx`) sao lưu.

## Hướng dẫn đưa mã nguồn lên GitHub và tự động Build APK
1. Tạo Repository mới trên GitHub với tên `LST-Orchid-Manager` (có thể chọn **Private**).
2. Giải nén file `LST_Orchid_Manager_V1.0.zip` vào máy tính, mở CMD/PowerShell tại thư mục giải nén và chạy:
   ```bash
   git init
   git branch -M main
   git add .
   git commit -m "Release V1.0: LST Orchid Manager"
   git remote add origin https://github.com/<TEN_TAI_KHOAN_CUA_BAN>/LST-Orchid-Manager.git
   git push -u origin main
   ```
3. Mở tab **Actions** trên GitHub Repository → chờ workflow **Build LST Orchid Manager APK** chạy xong (khoảng 3–5 phút).
4. Bấm vào lượt chạy vừa hoàn tất → cuộn xuống mục **Artifacts** để tải về:
   - `LST_Orchid_Manager_release` (chứa file `LST_Orchid_Manager.apk`)
   - `LST_Orchid_Manager_debug` (chứa file `LST_Orchid_Manager_debug.apk`)
5. Để tạo **GitHub Release** chính thức kèm file APK tải trực tiếp:
   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

## Hướng dẫn cấu hình Google API & Keystore
- Cấu hình Google Drive API & Google Sheets API: xem `docs/GOOGLE_CLOUD_SETUP.md`
- Tạo Android OAuth Client ID (SHA-1): xem `docs/OAUTH_ANDROID_SETUP.md`
- Tạo Keystore & GitHub Secrets ký bản Release: xem `docs/SIGNING_KEYSTORE_GUIDE.md`
