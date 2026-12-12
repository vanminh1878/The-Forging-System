# Thông báo đẩy và phiên bản ứng dụng

Cấu hình Firebase: [FIREBASE_PUSH.md](../release/FIREBASE_PUSH.md).

## Thiết bị

`POST /auth/devices` (đăng nhập) `{ token, platform: ANDROID|IOS|WEB, provider: FCM|APNS }`, `DELETE /auth/devices` `{ token }`. App gửi `provider: FCM` cho cả iOS.

## Khi nào có thông báo đẩy

| Sự kiện | Người nhận |
| --- | --- |
| Thông báo cá nhân (`notifyMember`) | Thiết bị của học viên đó |
| Thông báo chung (broadcast) | Học viên thuộc phạm vi gửi |
| Thông báo hộp thư nhân viên (`notifyStaff`) | Tài khoản `ACTIVE` giữ vai trò: `ADMIN` (gồm Super Admin), `COACH` (gồm Head Coach), `RECEPTIONIST` |
| Tăng `app.<nền tảng>_latest_build` (`APP_UPDATE`, không lưu vào hộp thư) | Mọi thiết bị của nền tảng đó |

- Gửi **sau khi commit**; gửi lỗi không làm hỏng nghiệp vụ.
- `data` của thông báo: `{ event, notificationId? }`.
- Ảnh banner (`SESSION_CANCELLED`, `RANK_EARNED`, `ARMORY_READY`, `BROADCAST`, `APP_UPDATE`): `{PUBLIC_BASE_URL}/static/push/<tên>.png`, chỉ gắn khi `PUBLIC_BASE_URL` là `https`. File nguồn ở `backend/assets/push/`.

## Admin: mẫu thông báo và thông báo chung

`GET /admin/notifications/templates`, `PUT /admin/notifications/templates/:event`, `POST /admin/notifications/broadcast` (Admin, Super Admin). Body, giới hạn độ dài và giới hạn hiện tại: [NTF_ADMIN_FE.md](../NTF_ADMIN_FE.md).

## GET `/app/version?platform=ANDROID|IOS`

Công khai (không cần đăng nhập). Trả 200:

```json
{ "data": { "latestBuild": 120, "minBuild": 100, "storeUrl": "https://play.google.com/store/apps/details?id=vn.hvp.hvp_forging" } }
```

`400 VALIDATION_ERROR` khi thiếu hoặc sai `platform`.

App: build đang cài `< minBuild` thì bắt buộc cập nhật; `< latestBuild` thì nhắc (được "Để sau"); `storeUrl` rỗng thì không nhắc.

## Cấu hình (`PUT /admin/settings/:key`, quyền Admin, nhóm `NOTIFICATION`)

| Key | Mặc định |
| --- | --- |
| `app.android_latest_build`, `app.ios_latest_build` | `0` (tắt) |
| `app.android_min_build`, `app.ios_min_build` | `0` (tắt) |
| `app.android_store_url` | Trang app trên Google Play |
| `app.ios_store_url` | rỗng |

Bản tối thiểu lớn hơn bản mới nhất: `400 MIN_BUILD_ABOVE_LATEST` (kiểm tra khi sửa một trong hai).
