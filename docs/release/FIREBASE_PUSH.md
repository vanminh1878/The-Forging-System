# Thông báo đẩy (Firebase) và thông báo cập nhật app

App và server chạy được khi **chưa** cấu hình Firebase, chỉ là không có thông báo đẩy. Làm các bước dưới đây một lần.

Cần chuẩn bị 2 file, lấy từ cùng một project Firebase:

| File | Dùng cho | Nơi đặt |
| --- | --- | --- |
| `google-services.json` | App Android | Máy dev: `mobile/android/app/`; CI: secret `GOOGLE_SERVICES_JSON` |
| Khoá service account (`...firebase-adminsdk...json`) | Server gửi thông báo | `.env.prod` trên server |

**Không commit hai file này, không gửi qua chat.** `google-services.json` đã nằm trong `.gitignore`.

## 1. Tạo project Firebase

1. Mở <https://console.firebase.google.com>, đăng nhập bằng tài khoản Google của phòng tập.
2. Bấm **Create a project** (Tạo dự án), đặt tên, ví dụ `HVP Boxing`.
3. Google Analytics: tắt cũng được. Bấm **Create project**.

Nếu đã có project Google Cloud dùng để upload lên Play, có thể chọn chính project đó ở bước 2.

## 2. Lấy `google-services.json` (Android)

1. Trang tổng quan project > bấm biểu tượng **Android** (Add app).
2. **Android package name**: `vn.hvp.hvp_forging` (gõ đúng từng ký tự).
3. App nickname: `HVP Android`. SHA-1: bỏ trống. Bấm **Register app**.
4. Bấm **Download google-services.json**. Các bước còn lại của trang đó (thêm Gradle, SDK) **bỏ qua**, code đã làm sẵn.
5. Máy dev: chép file vào `mobile/android/app/google-services.json`.

## 3. Đưa file lên GitHub cho bản phát hành

1. Copy nội dung file (sửa lại đường dẫn):

```powershell
Get-Content -Raw "C:\Users\<ten>\Downloads\google-services.json" | Set-Clipboard
```

2. GitHub > repo > **Settings > Secrets and variables > Actions > New repository secret**.
3. Name: `GOOGLE_SERVICES_JSON`. Secret: dán vào. Bấm **Add secret**.

Thiếu secret này thì workflow vẫn phát hành, kèm cảnh báo, và bản đó không có thông báo đẩy.

## 4. Lấy khoá service account cho server

1. Firebase Console > bánh răng **Project settings** > tab **Service accounts**.
2. Bấm **Generate new private key** > **Generate key**. Trình duyệt tải về một file JSON.
3. Tab **Cloud Messaging**: bảo đảm **Firebase Cloud Messaging API (V1)** đang **Enabled**.
4. Gộp file thành một dòng và copy (sửa lại đường dẫn):

```powershell
Get-Content -Raw "C:\Users\<ten>\Downloads\ten-file-khoa.json" | ConvertFrom-Json | ConvertTo-Json -Compress | Set-Clipboard
```

5. Trên server, mở `.env.prod` và thêm (giữ **nháy đơn** bao quanh JSON):

```text
PUSH_PROVIDER=fcm
FIREBASE_SERVICE_ACCOUNT_JSON='<dán dòng JSON vào đây>'
PUBLIC_BASE_URL=https://<domain-cua-ban>
```

`PUBLIC_BASE_URL` phải là `https` thì thông báo mới có ảnh banner (server phát ảnh tại `/static/push/`).

6. Chạy lại API:

```bash
docker compose --env-file .env.prod -f docker-compose.prod.yml up -d --build api
docker compose --env-file .env.prod -f docker-compose.prod.yml logs -f api
```

Khoá sai định dạng thì API dừng ngay lúc khởi động và log ghi `FIREBASE_SERVICE_ACCOUNT_JSON ...`.

7. Xoá file khoá trong thư mục Downloads sau khi đã cấu hình xong.

## 5. Thử trên điện thoại

1. Cài bản app có `google-services.json` (bản từ Google Play sau khi có secret).
2. Đăng nhập tài khoản học viên > màn **Đừng lỡ buổi tập nào** > **Bật thông báo** > **Cho phép**.
3. Đóng app. Bằng tài khoản coach/admin, **huỷ một buổi tập** của lớp mà học viên đó đang học.
4. Điện thoại nhận thông báo "BUỔI TẬP BỊ HUỶ"; bấm vào mở app.

Không nhận được thì kiểm tra: quyền thông báo của app trong Cài đặt máy; log API có `push: FCM could not deliver` không; chế độ tiết kiệm pin của máy. Server gửi thành công thì không ghi log.

Android: thông báo vào kênh **Thông báo HVP** (mức ưu tiên cao, hiện popup và có tiếng), app tạo kênh này ở lần mở đầu tiên. Nếu tin chỉ nằm im trong thanh thông báo, vào Cài đặt > Ứng dụng > app > Thông báo và kiểm tra kênh đó.

## 6. Thông báo cập nhật app

Sau khi bản mới **đã tải được** trên Google Play:

1. Đăng nhập admin > **Cấu hình > Khác > Phiên bản ứng dụng**.
2. **Android: bản mới nhất** = *version code* của bản đó (xem trong Play Console, hoặc bằng số lần chạy workflow cộng 100). Nhập lý do > **Lưu**.
   Mọi máy Android đã đăng ký nhận thông báo đẩy, và app hiện hộp "Nâng cấp đã sẵn sàng" (có nút Để sau).
3. Muốn **bắt buộc** cập nhật: đặt **Android: bản tối thiểu** (không lớn hơn bản mới nhất).

Chỉ các máy đã cài bản **có tính năng này** (từ bản phát hành này trở đi) mới được nhắc.

## 7. iOS

Code và workflow đã sẵn, **không cần máy Mac**. Dùng chung project Firebase và khoá service account ở trên.

Thiếu bước nào thì app iOS vẫn build và chạy được, chỉ không có thông báo đẩy.

### 7.1 Apple Developer

1. <https://developer.apple.com/account> > **Certificates, Identifiers & Profiles > Identifiers** > chọn App ID `vn.hvp.hvpForging`.
2. Tích **Push Notifications** > **Save**.
3. Mục **Profiles**: xoá profile **App Store** cũ của app này (profile tạo trước khi bật push không dùng được). Workflow TestFlight tự tạo profile mới.
4. Mục **Keys** > dấu **+** > đặt tên, tích **Apple Push Notifications service (APNs)** > **Register** > **Download** file `.p8` (chỉ tải được một lần). Ghi lại **Key ID**; **Team ID** nằm ở trang Membership.

### 7.2 Firebase

1. Trang tổng quan project > **Add app > iOS**, bundle ID `vn.hvp.hvpForging` (đúng chữ `F` hoa) > **Register app**.
2. Tải **`GoogleService-Info.plist`**; các bước thêm SDK bấm **Next** để qua.
3. **Project settings > Cloud Messaging > Apple app configuration > APNs Authentication Key > Upload**: chọn file `.p8`, nhập Key ID và Team ID.

### 7.3 GitHub

1. Copy nội dung file (sửa đường dẫn):

```powershell
Get-Content -Raw -Encoding UTF8 "C:\Users\<ten>\Downloads\GoogleService-Info.plist" | Set-Clipboard
```

2. **Settings > Secrets and variables > Actions**, tab **Secrets** > **New repository secret**, name `GOOGLE_SERVICE_INFO_PLIST`, dán nội dung.
3. Actions > **iOS TestFlight** > **Run workflow**. Mở bước **Set up push notifications (optional)**: phải thấy `Push notifications: on`.

| Thấy gì | Nghĩa là |
| --- | --- |
| Cảnh báo `No GOOGLE_SERVICE_INFO_PLIST secret` | Chưa tạo secret (hoặc tạo nhầm ở tab Variables) |
| Lỗi `belongs to '...', expected 'vn.hvp.hvpForging'` | File plist của app Firebase khác |
| Cảnh báo `Push notifications stay off ... lack Push Notifications` | Chưa làm bước 7.1.2 hoặc chưa xoá profile cũ (7.1.3) |

### 7.4 Sau khi cài từ TestFlight

1. Đăng nhập > **Bật thông báo** > **Allow**, rồi thử như mục 5.
2. Nhập **iOS: link cửa hàng** (link TestFlight hoặc App Store) và số build ở màn **Phiên bản ứng dụng** (mục 6) nếu muốn nhắc cập nhật.

### Ghi chú

- Ảnh banner trong thông báo trên iOS cần thêm Notification Service Extension (chưa làm): iOS chỉ hiện tiêu đề và nội dung.
- Workflow **Build mobile** tạo `.ipa` chưa ký nên không có quyền push; muốn nhận thông báo thì dùng bản TestFlight.
- Build trên máy Mac: đặt file plist vào `mobile/ios/Runner/`, và tạo `mobile/ios/Flutter/Push.xcconfig` với một dòng `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements` (cần profile có Push Notifications). Cả hai file đã bị gitignore.
- Hai workflow iOS đặt `FLUTTER_SWIFT_PACKAGE_MANAGER=false` (chỉ dùng CocoaPods) để thư viện Google của Firebase và của trình quét QR không bị liên kết hai lần.
