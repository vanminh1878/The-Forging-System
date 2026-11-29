# Điểm danh và xác nhận buổi (ATT)

Base URL `/api/v1`. Header `Authorization: Bearer <token>`. Quy ước chung xem [`README.md`](README.md).

Danh sách buổi và học viên của Coach xem [`schedule.md`](schedule.md) (`GET /coach/sessions`, `GET /coach/sessions/:id/roster`).

| Việc | API | Ai |
|---|---|---|
| Chấm một học viên của buổi (ATT-03) | `PUT /coach/sessions/:sessionId/attendances/:memberId` | Coach của buổi |

## Chấm có mặt / vắng

`PUT /coach/sessions/:sessionId/attendances/:memberId`

```json
{ "present": false, "note": "Báo ốm" }
```

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `present` | boolean | có | `false` = vắng mặt, `true` = có mặt (cần đã check-in) |
| `note` | string | không | Ghi chú của Coach, tối đa 500 ký tự, được trim. Bỏ qua field thì giữ ghi chú cũ, gửi `""` thì xoá |

**200**

```json
{ "data": {
  "attendanceId": "…", "sessionId": "…", "memberId": "…",
  "status": "ABSENT", "checkinAt": "2026-11-02T10:50:12.000Z",
  "completionPercent": null, "dpAwarded": 0, "marksAwarded": 0,
  "coachNote": "Báo ốm", "sessionRefunded": true
} }
```

### Quy tắc

- Chỉ Coach (hoặc Head Coach) **của buổi đó** chấm được. Admin và lễ tân không chấm.
- Chấm được **từ giờ bắt đầu** buổi, không có hạn chót. Buổi đã huỷ không chấm được.
- Học viên **chưa check-in** chỉ chấm được **vắng**. Nếu học viên có mặt, nhờ lễ tân check-in hộ (đến hết buổi).
- Chuyển trạng thái:

| Hiện tại | `present: false` | `present: true` |
|---|---|---|
| Chưa check-in (`UPCOMING`) | `ABSENT` | từ chối |
| Chờ Coach (`AWAITING_COACH`) | `ABSENT` | giữ nguyên |
| Vắng (`ABSENT`) | giữ nguyên | `AWAITING_COACH` nếu đã check-in |
| Chưa đạt (`CONFIRMED_FAIL`) | `ABSENT` | `AWAITING_COACH` |
| Đạt (`CONFIRMED_PASS`) | từ chối | từ chối |

- **Lượt tập của gói:** check-in đã trừ 1 lượt. Chấm vắng thì **hoàn lại** (`sessionRefunded: true`; gói đã hoàn thành do hết lượt được mở lại nếu còn hạn và học viên chưa có gói khác đang dùng). Sửa vắng thành có mặt thì **trừ lại**.
- Gửi lặp lại cùng nội dung không đổi gì, không hoàn hay trừ lượt lần nữa.
- Học viên nhận thông báo "VẮNG MẶT" khi bị chấm vắng. Mỗi thay đổi ghi audit `ATTENDANCE_REVIEWED`.

### Lỗi

| HTTP | `code` | Khi nào |
|---|---|---|
| 400 | `VALIDATION_ERROR` | Sai kiểu, id không phải UUID, ghi chú quá 500 ký tự |
| 401 / 403 | `UNAUTHORIZED` / `FORBIDDEN` | Chưa đăng nhập / không phải Coach |
| 404 | `NOT_FOUND` | Buổi không tồn tại hoặc của Coach khác |
| 404 | `MEMBER_NOT_IN_SESSION` | Học viên không thuộc buổi |
| 409 | `ATTENDANCE_ALREADY_PASSED` | Buổi đã xác nhận Đạt |
| 422 | `ATTENDANCE_NOT_CHECKED_IN` | Chấm có mặt khi chưa check-in |
| 422 | `SESSION_NOT_STARTED` | Chưa đến giờ bắt đầu |
| 422 | `SESSION_CANCELLED` | Buổi đã huỷ |
| 422 | `MEMBERSHIP_NOT_USABLE` | Sửa vắng thành có mặt nhưng gói đã hết hạn hoặc hết lượt |
