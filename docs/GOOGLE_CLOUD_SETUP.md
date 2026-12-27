# Hướng dẫn cấu hình Google Cloud Console (Drive API & Sheets API)

Để ứng dụng **LST ORCHID MANAGER** đồng bộ dữ liệu thật với Google Drive và Google Sheets cá nhân của bạn, hãy thực hiện lần lượt các bước sau trên máy tính:

## Bước 1: Tạo Project trên Google Cloud Console
1. Truy cập https://console.cloud.google.com/ và đăng nhập tài khoản Google của bạn.
2. Nhấn vào danh sách dự án ở góc trên bên trái → chọn **New Project**.
3. Đặt tên dự án: `LST-Orchid-Manager` → nhấn **Create**.
4. Chọn dự án vừa tạo làm dự án hiện hành.

## Bước 2: Bật Google Drive API và Google Sheets API
1. Ở menu bên trái, vào **APIs & Services** → **Library**.
2. Tìm kiếm **Google Drive API** → bấm vào → nhấn **Enable**.
3. Quay lại **Library**, tìm kiếm **Google Sheets API** → bấm vào → nhấn **Enable**.

## Bước 3: Cấu hình màn hình xác thực OAuth Consent Screen
1. Vào **APIs & Services** → **OAuth consent screen** (hoặc **Google Auth Platform** → **Branding / Audience**).
2. Chọn loại người dùng: **External** → nhấn **Create**.
3. Điền các thông tin bắt buộc:
   - **App name**: `LST ORCHID MANAGER`
   - **User support email**: Email Google của bạn.
   - **Developer contact information**: Email Google của bạn.
4. Nhấn **Save and Continue**.
5. Tại mục **Scopes**, bấm **Add or Remove Scopes**, thêm phạm vi:
   - `https://www.googleapis.com/auth/drive.file`
   *(Quyền tối thiểu: ứng dụng chỉ đọc/ghi thư mục `LST_ORCHID_MANAGER` do chính ứng dụng tạo ra).*
6. Tại mục **Test users**, bấm **Add Users** và **nhập chính địa chỉ Gmail bạn sẽ dùng để đăng nhập trên điện thoại**. (Bước này rất quan trọng khi app ở chế độ Testing cá nhân).
7. Nhấn **Save and Continue** để hoàn tất.

Tiếp tục xem file `docs/OAUTH_ANDROID_SETUP.md` để tạo OAuth Client ID cho Android.
