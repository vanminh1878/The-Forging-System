# NTF-10 → NTF-12: Admin mẫu thông báo và thông báo chung (mobile)

Feature: `mobile/lib/features/notifications_admin/`. Backend có sẵn (NTF-08, NTF-09), không thêm endpoint hay migration.

## Màn hình

| Task | Màn | Đường dẫn |
| --- | --- | --- |
| – | Tab "Thông báo": 2 nút vào phía trên hộp thư Admin | `/admin/notifications` |
| NTF-10 | Danh sách mẫu thông báo | `/admin/notifications/templates` |
| NTF-11 | Sửa một mẫu | `/admin/notifications/templates/:event` |
| NTF-12 | Gửi thông báo chung | `/admin/notifications/broadcast` |

Chỉ vai trò Admin (gồm Super Admin) vào được: route nằm trong khu `/admin`, backend dùng `RoleGroup.ADMINS`.

## API dùng

| Method, path | Body | Trả về |
| --- | --- | --- |
| `GET /admin/notifications/templates` | – | `[{ eventType, title, body, isEnabled, ... }]` |
| `PUT /admin/notifications/templates/:event` | `{ title, body, isEnabled }` | 204; `404` nếu sự kiện không có mẫu mặc định |
| `POST /admin/notifications/broadcast` | `{ scope: all\|branch\|rank, branchId?, rankId?, title, body }` | `{ id, audienceCount }` |
| `GET /branches`, `GET /ranks` | – | Danh sách để chọn phạm vi |

`title` 2–120, `body` 2–1000 ký tự (tính sau khi trim, theo đơn vị UTF-16 nên một emoji tính là 2).

## Quy tắc trên app

- Tên mẫu, thời điểm gửi và biến `{...}` không được server trả về: app giữ bảng `domain/template_catalog.dart`. **Thêm mẫu hoặc biến mới ở backend thì phải cập nhật bảng này.** Sự kiện app chưa biết sẽ hiện bằng mã sự kiện và được giữ các biến đang có.
- Không cho lưu biến mà sự kiện không cung cấp (server sẽ in nguyên `{biến}` cho học viên).
- Tắt một mẫu và gửi thông báo chung đều phải xác nhận.
- Mất mạng khi đang gửi thông báo chung: app cảnh báo thông báo có thể đã được gửi.
- Thoát khỏi form đang nhập dở thì hỏi trước khi bỏ.

## Giới hạn hiện tại (backend)

- Trong 10 mẫu, server mới gửi theo mẫu ở 6 sự kiện: `SESSION_COMPLETED`, `NEAR_RANK`, `RANK_EARNED`, `STREAK_WARNING`, `MEMBERSHIP_EXPIRE`, `LEADERBOARD_TOP`. Sửa hoặc tắt `STREAK_LOST`, `INACTIVE_7D`, `COMEBACK_BONUS` chưa có tác dụng vì chưa có chỗ phát; `ARMORY_READY` đang dùng nội dung viết cứng trong `redemption.service.ts`.
- Sửa mẫu chưa ghi `audit_logs`.
- Broadcast chưa có khóa idempotency, chưa có lịch sử gửi và chưa xem trước được số người nhận.
- Chưa có "khôi phục nội dung mặc định" cho mẫu.

## Test

- `mobile/test/features/notifications_admin/`: quy tắc, repository, 3 màn hình, tab và chặn vai trò khác.
- `backend/tests/integration/notifications-admin.test.ts`: 200/204, 400, 401, 403, 404, audit của broadcast, đếm người nhận theo chi nhánh.
