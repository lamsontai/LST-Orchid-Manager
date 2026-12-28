# LST ORCHID MANAGER (V2.0)

Ứng dụng Android quản lý bộ sưu tập hoa lan cá nhân toàn diện, tích hợp **Quản lý Chi phí & Giá vốn từng cây lan**, **Kho vật tư FIFO (Phân bón & Thuốc BVTV)**, **Phân bổ tiền điện máy bơm tự động**, **QR Code / Barcode Code 128** và **Đồng bộ hai chiều Google Drive / Google Sheets**.

## Các tính năng nổi bật trong phiên bản V2.0 (`2.0.0+7`)
- **Quản lý Chi phí ban đầu & Nhân giống cây mẹ – cây con:**
  - Ghi nhận Tiền mua cây, Tiền chậu ban đầu, Tiền móc treo ban đầu (đơn vị VNĐ).
  - Tách 1 hoặc nhiều cây con từ cây mẹ: tự động phân bổ đều giá vốn còn lại của cây mẹ theo công thức `Vốn còn lại / (1 + Số cây con)`, bảo toàn tuyệt đối tổng giá vốn, không thay đổi giá vốn cây con cũ và lưu lịch sử từng đợt nhân giống.
- **Quản lý Chi phí điện máy bơm & Phân bổ hằng ngày:**
  - Cấu hình công suất (W), số phút/ngày, đơn giá điện (VNĐ/kWh), ngày áp dụng theo từng phiên bản (không ảnh hưởng dữ liệu lịch sử).
  - Tự động tính điện năng `W × phút / 60 / 1000 × đơn giá`, phân bổ đều cho các cây đang hoạt động và chống ghi trùng theo ngày + máy bơm.
- **Kho Phân bón & Thuốc BVTV theo phương pháp FIFO:**
  - Danh mục riêng cho Phân bón và Thuốc BVTV (bổ sung Hoạt chất, Quy cách, đơn vị `gram/ml/lít` không tự quy đổi).
  - Nhập kho theo lô, cảnh báo vật tư sắp hết hạn (<=30 ngày) hoặc quá hạn, xuất kho FIFO trừ lô cũ nhất trước, hỗ trợ bón/phun 1 lần cho nhiều cây và ghi nhận chi phí riêng cho từng cây.
- **Tab "Chi phí & Giá vốn" trong Chi tiết cây & Dashboard Tài chính toàn vườn:**
  - Biểu đồ cơ cấu chi phí (Donut), biểu đồ chi phí theo tháng/năm (Bar), lọc theo khoảng thời gian & trạng thái cây, Top 10 cây giá vốn cao nhất, xuất Excel chi tiết và hủy giao dịch bằng **Giao dịch đảo (Reversal)** tự động hoàn kho FIFO.
- **Cấu trúc Google Drive gọn gàng (2 thư mục con):**
  - `LST_ORCHID_MANAGER/Database/` (Google Sheets `LST_Orchid_Database` gồm 11 trang tính + file Excel sao lưu + Conflict Log).
  - `LST_ORCHID_MANAGER/Images/` (Hình ảnh cây lan phân theo từng mã cây).

## Nâng cấp an toàn từ V1.4 lên V2.0
- SQLite tự động di trú từ phiên bản 2 lên 3, giữ nguyên 100% cây lan, ảnh, lịch sử chăm sóc và tự động chuyển `gia_mua` cũ thành giao dịch `INITIAL_PURCHASE` trong sổ cái `Cost_Transactions`.
- Google Sheets tự động bổ sung 5 cột mới vào cuối trang `Orchids` và khởi tạo thêm 7 trang tính mới mà không ghi đè dữ liệu cũ.

## Hướng dẫn cập nhật lên GitHub & Build APK
1. Giải nén `LST_Orchid_Manager_V2.0.zip`, mở vào **bên trong** thư mục `LST-Orchid-Manager`.
2. Trên GitHub Repository `LST-Orchid-Manager`, bấm **Add file** → **Upload files**, nhấn `Ctrl + A` kéo thả đè toàn bộ các tệp và thư mục lên nhánh `main` → bấm **Commit changes**.
3. Mở tab **Actions** → chờ workflow **Build LST Orchid Manager APK** hoàn tất (3–5 phút) → tải Artifact `LST_Orchid_Manager_release` (chứa `LST_Orchid_Manager.apk`) cài đè trực tiếp lên điện thoại Android.
