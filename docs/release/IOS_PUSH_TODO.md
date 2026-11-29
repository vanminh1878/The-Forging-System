# TODO: bật thông báo đẩy cho iOS

**Tạm hoãn từ 29/11/2026:** tài khoản Apple đang bị khóa. Android không bị ảnh hưởng.

Hướng dẫn chi tiết từng bước: [FIREBASE_PUSH.md, mục 7](FIREBASE_PUSH.md#7-ios).

## Đã xong trong repo

- [x] Code app: đăng ký thiết bị, thẻ thông báo trong app, nhắc cập nhật.
- [x] Project iOS: quyền push, chế độ nền, chép `GoogleService-Info.plist` vào app nếu có.
- [x] Hai workflow iOS đọc secret `GOOGLE_SERVICE_INFO_PLIST`; thiếu thì vẫn build, chỉ tắt push.

Chưa kiểm chứng: cài pod, build Xcode, ký app, nhận thông báo trên iPhone.

## Làm được ngay (không cần tài khoản Apple)

- [ ] Firebase: **Add app > iOS**, bundle ID `vn.hvp.hvpForging`, tải `GoogleService-Info.plist` và cất giữ.
- [ ] GitHub, tab **Secrets**: tạo `GOOGLE_SERVICE_INFO_PLIST` bằng toàn bộ nội dung file.
- [ ] Sau khi commit và push: chạy workflow **Build mobile** (tạo `.ipa` chưa ký, không cần tài khoản Apple) để biết Firebase có xung đột với thư viện quét QR (ML Kit) khi cài pod hay không. Lỗi thì lưu lại log của bước bị đỏ.

## Chờ mở khóa tài khoản Apple

- [ ] Mở khóa tại trang chính thức của Apple: nút **Yêu cầu truy cập** hoặc <https://iforgot.apple.com>. Kiểm tra địa chỉ đúng là `apple.com` trước khi nhập thông tin.
- [ ] Đăng nhập <https://developer.apple.com/account>, kiểm tra gói Apple Developer còn hạn.
- [ ] Kiểm tra khoá App Store Connect API (secret `ASC_ISSUER_ID`, `ASC_KEY_ID`, `ASC_PRIVATE_KEY`) còn dùng được; bị thu hồi thì tạo khoá mới và cập nhật secret.
- [ ] **Identifiers** > `vn.hvp.hvpForging` > tích **Push Notifications** > **Save**.
- [ ] **Profiles**: xoá profile App Store cũ của app (workflow tự tạo cái mới).
- [ ] **Keys**: tạo khoá **APNs**, tải file `.p8` (chỉ tải được một lần), ghi **Key ID** và **Team ID**.
- [ ] Firebase > **Project settings > Cloud Messaging**: upload file `.p8`, nhập Key ID và Team ID.
- [ ] Chạy workflow **iOS TestFlight**; bước push phải in `Push notifications: on`.
- [ ] Cài bản TestFlight trên iPhone, bật thông báo, thử huỷ một buổi tập để nhận thông báo.
- [ ] Admin > **Cấu hình > Khác > Phiên bản ứng dụng**: nhập **iOS: link cửa hàng** và số build mới nhất.

## Để sau

- [ ] Ảnh banner trong thông báo trên iOS: cần thêm Notification Service Extension.

**Không commit** `GoogleService-Info.plist`, file `.p8` hay mật khẩu vào repo, và không gửi qua chat.
