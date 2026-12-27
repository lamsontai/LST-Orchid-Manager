# Hướng dẫn tạo Android OAuth Client ID (Không lưu Client Secret trong code)

Với ứng dụng Android, Google OAuth 2.0 xác thực trực tiếp bằng **Package Name** và **Mã vân tay SHA-1** của khóa ký APK — bạn **không cần** và **không nên** lưu Client Secret vào mã nguồn GitHub.

## Bước 1: Lấy mã SHA-1 của ứng dụng
* **Đối với bản Release (khuyến nghị dùng lâu dài):**
  Sau khi tạo file keystore theo hướng dẫn tại `docs/SIGNING_KEYSTORE_GUIDE.md`, chạy lệnh trên Command Prompt / Terminal:
  ```bash
  keytool -list -v -keystore upload-keystore.jks -alias lst_orchid
  ```
  Sao chép dòng **SHA1** (dạng `AA:BB:CC:...`).

* **Đối với bản Debug (chạy thử nghiệm):**
  Nếu bạn build bằng máy cá nhân:
  ```bash
  keytool -list -v -keystore "%USERPROFILE%\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
  ```

## Bước 2: Tạo OAuth Client ID cho Android
1. Trên Google Cloud Console, vào **APIs & Services** → **Credentials**.
2. Nhấn **+ Create Credentials** → chọn **OAuth client ID**.
3. Chọn **Application type**: `Android`.
4. Điền thông tin:
   - **Name**: `LST Orchid Manager Android`
   - **Package name**: `com.lst.orchid` *(phải khớp chính xác với `applicationId` trong `android/app/build.gradle`)*
   - **SHA-1 certificate fingerprint**: Dán mã SHA-1 vừa lấy ở Bước 1.
5. Nhấn **Create**.

*(Chờ khoảng 5–10 phút để Google cập nhật cấu hình, sau đó bạn có thể mở ứng dụng trên điện thoại, vào tab **Cài đặt** → **Đăng nhập Google** và sử dụng ngay.)*
