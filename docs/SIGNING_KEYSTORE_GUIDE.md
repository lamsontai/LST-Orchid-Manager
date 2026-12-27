# Hướng dẫn tạo Keystore và cấu hình GitHub Secrets để ký APK Release

Tuyệt đối **KHÔNG** tải file `.jks` hoặc mật khẩu keystore lên GitHub Repository. Thay vào đó, lưu an toàn trong **GitHub Secrets**.

## Bước 1: Tạo file Keystore trên Windows
Mở Command Prompt (CMD) hoặc PowerShell (máy có cài Java JDK) và chạy:
```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias lst_orchid
```
Nhập mật khẩu và thông tin theo hướng dẫn (ghi nhớ mật khẩu và alias `lst_orchid`).

## Bước 2: Chuyển file Keystore sang chuỗi Base64
Trong PowerShell:
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard
```
*(Lệnh trên tự động copy toàn bộ chuỗi Base64 vào Clipboard).*

## Bước 3: Thêm 4 biến bảo mật vào GitHub Secrets
1. Mở Repository `LST-Orchid-Manager` trên GitHub.
2. Vào **Settings** → **Secrets and variables** → **Actions**.
3. Nhấn **New repository secret** và tạo đủ 4 biến sau:
   - `ANDROID_KEYSTORE_BASE64`: Dán chuỗi Base64 ở Bước 2.
   - `KEYSTORE_PASSWORD`: Mật khẩu keystore bạn đã đặt.
   - `KEY_ALIAS`: `lst_orchid`
   - `KEY_PASSWORD`: Mật khẩu key (thường giống `KEYSTORE_PASSWORD`).

Sau khi thêm xong, mỗi lần bạn push code hoặc gắn tag `v1.0.0`, GitHub Actions sẽ tự động ký và đóng gói file `LST_Orchid_Manager.apk` bản Release hoàn chỉnh.
