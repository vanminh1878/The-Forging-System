# Điểm danh và xác nhận buổi (ATT)

Base URL `/api/v1`. Header `Authorization: Bearer <token>`. Quy ước chung xem [`README.md`](README.md).

Danh sách buổi và học viên của Coach xem [`schedule.md`](schedule.md) (`GET /coach/sessions`, `GET /coach/sessions/:id/roster`).

| Việc | API | Ai |
|---|---|---|
| Chấm một học viên của buổi (ATT-03, ATT-04) | `PUT /coach/sessions/:sessionId/attendances/:memberId` | Coach của buổi |
| Chấm nhiều học viên một lần (ATT-05) | `POST /coach/sessions/:sessionId/attendances/bulk` | Coach của buổi |
| Lịch sử xác nhận (ATT-07) | `GET /coach/attendance-history` | Coach |
| Nhật ký tập luyện của học viên (ATT-08) | `GET /me/work-log` | Học viên |
| Sửa ghi chú của Coach (ATT-08) | `PUT /coach/sessions/:sessionId/attendances/:memberId/note` | Coach của buổi |
| Kết quả Academy / kiểm tra của một học viên (ATD-03) | `PUT /coach/sessions/:sessionId/attendances/:memberId/academy-result` | Coach của buổi |
| Kết quả Academy / kiểm tra hàng loạt (ATD-03) | `POST /coach/sessions/:sessionId/academy-results/bulk` | Coach của buổi |
| Hạn mức thái độ còn lại (ATD-04) | `GET /coach/attitude-quota` | Coach |

## Chấm một học viên

`PUT /coach/sessions/:sessionId/attendances/:memberId`

```json
{ "present": true, "completionPercent": 80, "attitude": true, "attitudeReason": "Hỗ trợ bạn tập", "note": "Thủ tốt" }
```

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `present` | boolean | có | `false` = vắng mặt, `true` = có mặt (cần đã check-in) |
| `completionPercent` | số nguyên 0–100 | khi `present: true` | Không gửi khi vắng |
| `attitude` | boolean | không | Trao điểm thái độ; chỉ khi có mặt |
| `attitudeReason` | string | khi `attitude: true` | 1–200 ký tự, được trim |
| `note` | string | không | Ghi chú của Coach, tối đa 500 ký tự, được trim. Bỏ qua field thì giữ ghi chú cũ, gửi `""` thì xoá |

**200**

```json
{ "data": {
  "attendanceId": "…", "sessionId": "…", "memberId": "…",
  "status": "CONFIRMED_PASS", "checkinAt": "2026-11-02T10:50:12.000Z",
  "completionPercent": 80, "dpAwarded": 60, "marksAwarded": 10, "attitudeGranted": true,
  "coachNote": "Thủ tốt", "sessionRefunded": false,
  "warnings": []
} }
```

`dpAwarded` / `marksAwarded` là số **đã ghi sổ** cho buổi này (gồm điểm thái độ, sau trần tháng).

### Quyền và thời điểm

- Chỉ Coach (hoặc Head Coach) **của buổi đó** chấm được. Admin và lễ tân không chấm.
- Chấm được **từ giờ bắt đầu** buổi, không có hạn chót. Buổi đã huỷ không chấm được. Tuần streak đã chốt không tính lại.
- Học viên **chưa check-in** chỉ chấm được **vắng**. Nếu học viên có mặt, nhờ lễ tân check-in hộ (đến hết buổi).

### Chuyển trạng thái

| Hiện tại | Vắng | Có mặt, dưới ngưỡng | Có mặt, đạt ngưỡng |
|---|---|---|---|
| Chưa check-in (`UPCOMING`) | `ABSENT` | từ chối | từ chối |
| Chờ Coach (`AWAITING_COACH`) | `ABSENT` | `CONFIRMED_FAIL` | `CONFIRMED_PASS` |
| Vắng (`ABSENT`) | giữ nguyên | `CONFIRMED_FAIL` nếu đã check-in | `CONFIRMED_PASS` nếu đã check-in |
| Chưa đạt (`CONFIRMED_FAIL`) | `ABSENT` | `CONFIRMED_FAIL` | `CONFIRMED_PASS` |
| Đạt (`CONFIRMED_PASS`) | từ chối | từ chối | chỉ nhận lại đúng nội dung cũ |

- Ngưỡng đạt: `points.completion_threshold` (mặc định 70%).
- **Đạt là cuối cùng.** Gửi lại đúng `completionPercent` và `note` cũ (mất mạng, bấm lặp) trả 200 với kết quả đã ghi, không cộng thêm; nội dung khác trả 409. Sửa điểm bằng điều chỉnh của quản trị viên.
- **Lượt tập của gói:** check-in đã trừ 1 lượt. Chấm vắng thì **hoàn lại** (`sessionRefunded: true`; gói đã hoàn thành do hết lượt được mở lại nếu còn hạn và học viên chưa có gói khác đang dùng). Sửa vắng thành có mặt thì **trừ lại**. Chưa đạt vẫn tính lượt.

### Cách tính điểm (DP V2)

Chỉ buổi `CONFIRMED_PASS` mới phát sinh điểm.

| Phần | DP | Setting |
|---|---|---|
| Đúng giờ (check-in ≤ giờ bắt đầu + ân hạn) | 5 | `points.session_ontime_dp`; ân hạn `attendance.on_time_grace_minutes` (0 phút), buổi có `onTimeGraceMinutes` riêng thì dùng của buổi |
| Hoàn thành ≥ ngưỡng | 10 | `points.session_drill_dp` |
| Thái độ (nếu Coach trao) | 5 | `points.attitude_dp` |
| Hoàn thành buổi | phần còn lại của DP tối đa | DP tối đa theo loại buổi (`session_types.max_dp`, hoặc mức riêng của buổi) |

| Loại buổi | Tối đa | Hoàn thành | Không tính thái độ, đúng giờ |
|---|---|---|---|
| Group | 60 | 40 | 55 |
| PT 1:1 | 65 | 45 | 60 |
| Workshop | 80 (đến 100) | 60 (80) | 75 (95) |
| Sparring | 100 (đến 150) | 80 (130) | 95 (145) |

- **Marks:** +5 (`points.session_marks`) mỗi buổi đạt, tối đa **1 lần mỗi ngày**. Thái độ thêm `points.attitude_marks` (5).
- **Buổi Academy hoặc buổi kiểm tra:** đạt thì chưa cộng điểm buổi (chờ kết quả kiểm tra), cảnh báo `ACADEMY_POINTS_PENDING`. Vẫn trao được thái độ.
- **Một buổi thường mỗi ngày** (theo ngày địa phương của buổi): buổi đạt thứ hai trong ngày vẫn ghi Đạt nhưng 0 DP/Marks và không trao thái độ (`DAILY_LIMIT_REACHED`). Workshop và Sparring không bị giới hạn này (vẫn có DP, Marks buổi chỉ 1 lần/ngày).
- **Giới hạn thái độ:** mỗi Coach tối đa `points.coach_attitude_limit_per_day` (12) lượt/ngày và `points.coach_attitude_limit_per_month` (120) lượt/tháng.
- Điểm ghi sổ theo **thời điểm xác nhận**, chịu trần tháng 1200 DP / 150 Marks. Sổ cái: nguồn `SESSION` và `ATTITUDE`, mỗi buổi tối đa một dòng mỗi nguồn.
- Chuỗi tập (streak) đếm số **ngày** có buổi đạt, không đếm số buổi.

### Cảnh báo (`warnings[]`)

Đánh giá đã được lưu nhưng một phần không xảy ra. Mỗi phần tử `{ "code", "message" }`.

| `code` | Khi nào |
|---|---|
| `DAILY_LIMIT_REACHED` | Đã có buổi được tính trong ngày |
| `ACADEMY_POINTS_PENDING` | Buổi Academy / kiểm tra |
| `ATTITUDE_REQUIRES_PASS` | Trao thái độ cho buổi chưa đạt |
| `COACH_ATTITUDE_LIMIT` | Coach hết lượt trao thái độ |
| `ATTITUDE_NOT_GRANTED` | Gửi thêm thái độ cho buổi đã xác nhận trước đó |

### Thông báo và audit

- `ABSENT` ("VẮNG MẶT") khi bị chấm vắng, `BELOW_THRESHOLD` ("CHƯA ĐẠT NGƯỠNG") khi chưa đạt, `SESSION_COMPLETED` (mẫu "WORK DONE", chỉnh được ở quản trị) khi được cộng DP. Mỗi loại tối đa một lần cho mỗi buổi.
- Mỗi thay đổi ghi audit `ATTENDANCE_REVIEWED` (trước/sau, kèm lý do).

### Lỗi

| HTTP | `code` | Khi nào |
|---|---|---|
| 400 | `VALIDATION_ERROR` | Sai kiểu, thiếu field bắt buộc, id không phải UUID, quá độ dài |
| 401 / 403 | `UNAUTHORIZED` / `FORBIDDEN` | Chưa đăng nhập / không phải Coach |
| 404 | `NOT_FOUND` | Buổi không tồn tại hoặc của Coach khác |
| 404 | `MEMBER_NOT_IN_SESSION` | Học viên không thuộc buổi |
| 409 | `ATTENDANCE_ALREADY_PASSED` | Buổi đã xác nhận Đạt |
| 422 | `ATTENDANCE_NOT_CHECKED_IN` | Chấm có mặt khi chưa check-in |
| 422 | `SESSION_NOT_STARTED` | Chưa đến giờ bắt đầu |
| 422 | `SESSION_CANCELLED` | Buổi đã huỷ |
| 422 | `MEMBERSHIP_NOT_USABLE` | Sửa vắng thành có mặt nhưng gói đã hết hạn hoặc hết lượt |

## Chấm hàng loạt

`POST /coach/sessions/:sessionId/attendances/bulk`

```json
{ "memberIds": ["…", "…"], "present": true, "completionPercent": 80, "note": "Buổi tốt" }
```

`memberIds`: 1–100 UUID, không trùng. Các field còn lại giống chấm một học viên và áp dụng **chung** cho cả danh sách (kể cả `attitude`). Quyền, thời điểm và cách tính điểm cũng giống.

**200**

```json
{ "data": {
  "sessionId": "…",
  "results": [
    { "memberId": "…", "outcome": "REVIEWED", "review": { "status": "CONFIRMED_PASS", "dpAwarded": 55, "warnings": [] } },
    { "memberId": "…", "outcome": "SKIPPED", "error": { "code": "ATTENDANCE_NOT_CHECKED_IN", "message": "…" } }
  ],
  "summary": { "total": 2, "reviewed": 1, "skipped": 1 }
} }
```

- `results` theo đúng thứ tự `memberIds`; `review` có cùng dạng với `data` của API chấm một học viên.
- Học viên không chấm được bị **bỏ qua**, không thay đổi gì của họ, những người khác vẫn được lưu: `MEMBER_NOT_IN_SESSION`, `ATTENDANCE_ALREADY_PASSED`, `ATTENDANCE_NOT_CHECKED_IN`, `MEMBERSHIP_NOT_USABLE`.
- Lỗi khác (buổi không phải của mình, chưa bắt đầu, đã huỷ, lỗi hệ thống) làm **cả lô** thất bại, không lưu gì.
- Gửi lại cùng một lô không cộng điểm lần nữa.
- Khi trao thái độ mà Coach sắp hết lượt: một số người được trao, số còn lại có cảnh báo `COACH_ATTITUDE_LIMIT`.

## Sau khi một buổi được tính (ATT-06)

Mỗi buổi **Đạt và được tính** (tức không phải buổi thường thứ hai trong ngày) phát event nội bộ `ATTENDANCE_CONFIRMED` đúng một lần, trong cùng transaction: nếu một bước dưới đây lỗi thì cả lần xác nhận bị huỷ. Buổi Academy/kiểm tra và Workshop/Sparring cũng được tính. FE không cần gọi thêm API.

### Thử thách

Thử thách đang mở, hoàn thành bằng điểm danh (`completionMethod: ATTENDANCE`) mà học viên đã được tham gia sẽ tăng 1 tiến độ: buổi kiểm tra tính cho ngữ cảnh `EXAM`, buổi Workshop cho `WORKSHOP`, buổi khác cho `SESSION`. Đủ mục tiêu thì chuyển sang chờ Coach xác nhận thưởng. Thời hạn thử thách so với **thời điểm xác nhận**.

### Tiến độ khoá học

- Khoá được tính: khoá mà gói bị trừ lượt mở ra; gói không gắn khoá thì lấy khoá của lớp. Không có cả hai thì bỏ qua.
- Gói thử và gói từ 31 ngày trở xuống **không** tính khoá.
- Mỗi buổi cộng 1 bài (tự tạo ghi danh ở buổi đầu; ghi danh đã bỏ thì tạo mới).
- Đủ số bài của khoá: ghi danh chuyển `COMPLETED`, hệ thống xét lại hạng ngay (điều kiện khoá học của hạng). Chưa có điểm thưởng hay thông báo hoàn thành khoá.
- Audit `COURSE_PROGRESS_UPDATED` / `COURSE_COMPLETED`. Học viên xem tiến độ ở `GET /courses`.

### Thưởng quay lại (CMB-01..04)

Học viên **Đạt** một buổi sau khi đã vắng **từ 14 ngày trở lên** được cộng **50 DP** (nguồn `COMEBACK`), kèm thông báo `COMEBACK_BONUS` ("Sau N ngày vắng, bạn nhận +50 DP"). Không có API mới; thưởng chạy trong cùng transaction với lần xác nhận.

- Số ngày vắng = số ngày lịch (giờ `APP_TIMEZONE`) giữa buổi này và **buổi Đạt gần nhất trước đó**. Buổi Chưa đạt, buổi Vắng và buổi chỉ check-in không làm mốc. Đúng 14 ngày thì được thưởng, 13 ngày thì không.
- **Mỗi lần vắng chỉ được thưởng một lần**: khoá chống trùng là `comeback:<id buổi Đạt trước đó>`. Gửi lại cùng lần xác nhận, xác nhận hàng loạt lặp lại, hoặc xác nhận muộn một buổi cũ đều không cộng thêm. Mỗi lần vắng mới (lại ≥ 14 ngày) được thưởng một lần nữa.
- Buổi Đạt đầu tiên của học viên không được thưởng (chưa từng vắng). Buổi thường thứ hai trong ngày không được tính nên không thưởng.
- Thưởng **chịu trần DP tháng** như các nguồn SESSION, ATTITUDE, ACADEMY, CHALLENGE. Còn chỗ một phần thì cộng phần còn lại và thông báo đúng số DP đã cộng; trần đã đầy thì ghi dòng 0 DP (`isCapped`), không gửi thông báo, và lần vắng đó coi như đã dùng.
- Cấu hình: `points.comeback_gap_days` (14) và `points.comeback_dp` (50); đặt `points.comeback_dp` = 0 để tắt. Học viên xem dòng thưởng ở `GET /me/points/transactions?source=COMEBACK`.

## Lịch sử xác nhận của Coach (ATT-07)

`GET /coach/attendance-history`: các lượt **chính Coach đang đăng nhập** đã chấm, mới nhất trước. Quyền: Coach.

| Query | Mặc định | Ghi chú |
|---|---|---|
| `from`, `to` | không lọc | Ngày địa phương `YYYY-MM-DD` của **lúc xác nhận**, tính cả hai đầu; `to` ≥ `from` |
| `status` | không lọc | `CONFIRMED_PASS`, `CONFIRMED_FAIL`, `ABSENT` |
| `page`, `limit` | 1, 20 | `limit` tối đa 100 |

```json
{ "data": [ {
  "attendanceId": "…",
  "session": { "id": "…", "title": "Boxing tối", "sessionType": "GROUP", "isExam": false,
               "startsAt": "…", "branch": { "id": "…", "name": "…" } },
  "member": { "id": "…", "memberCode": "HVP0001", "fullName": "Nguyễn Văn An", "avatarUrl": null },
  "status": "CONFIRMED_PASS", "completionPercent": 80,
  "dpAwarded": 60, "marksAwarded": 10, "attitudeGranted": true, "attitudeReason": "Chủ động",
  "coachNote": "Thủ tốt", "confirmedAt": "2026-11-02T12:05:00.000Z"
} ],
  "meta": { "page": 1, "limit": 20, "total": 1, "totalPages": 1,
            "totals": { "passed": 1, "dp": 60, "marks": 10, "attitude": 1 } } }
```

- Mỗi học viên của một buổi là một dòng, theo trạng thái **hiện tại** (chấm lại thì dòng được cập nhật, không thêm dòng).
- `meta.totals` tính trên **toàn bộ** kết quả lọc, không chỉ trang đang xem.
- Lỗi: 400 `VALIDATION_ERROR`, 401, 403.

## Nhật ký tập luyện của học viên (ATT-08)

`GET /me/work-log`: lịch sử tập của chính học viên, buổi mới nhất trước. Quyền: học viên. Gồm các buổi đã check-in hoặc đã được chấm; buổi mới đăng ký, chưa có gì xảy ra thì không hiện (xem ở lịch).

| Query | Mặc định | Ghi chú |
|---|---|---|
| `from`, `to` | không lọc | Ngày địa phương `YYYY-MM-DD` của **buổi tập**, tính cả hai đầu |
| `status` | không lọc | `AWAITING_COACH`, `CONFIRMED_PASS`, `CONFIRMED_FAIL`, `ABSENT` |
| `page`, `limit` | 1, 20 | `limit` tối đa 100 |

```json
{ "data": [ {
  "attendanceId": "…",
  "session": { "id": "…", "title": "Boxing tối", "sessionType": "GROUP", "isExam": false, "date": "2026-11-02",
               "startsAt": "…", "endsAt": "…", "branch": { "id": "…", "name": "…" },
               "coach": { "id": "…", "fullName": "…" }, "lessonPlan": { "id": "…", "title": "…" } },
  "status": "CONFIRMED_PASS", "checkinAt": "…", "completionPercent": 90,
  "dpAwarded": 60, "marksAwarded": 10, "attitudeGranted": true, "attitudeReason": "Chủ động",
  "coachNote": "Thủ tốt", "confirmedAt": "…"
} ],
  "meta": { "page": 1, "limit": 20, "total": 1, "totalPages": 1,
            "totals": { "passed": 1, "dp": 60, "marks": 10, "attitude": 1 } } }
```

- `lessonPlan` là `null` khi buổi không gắn giáo án. `confirmedAt` là `null` khi còn chờ Coach.
- `meta.totals` tính trên toàn bộ kết quả lọc.

## Ghi chú của Coach (ATT-08)

`PUT /coach/sessions/:sessionId/attendances/:memberId/note`

```json
{ "note": "Tiến bộ rõ rệt" }
```

- `note` bắt buộc, tối đa 500 ký tự, được trim; gửi `""` để xoá.
- Chỉ Coach của buổi; từ giờ bắt đầu; buổi không bị huỷ; học viên đã check-in hoặc đã được chấm.
- Sửa được **cả khi buổi đã Đạt**; không đổi trạng thái, điểm hay lượt tập. Không gửi thông báo. Thay đổi ghi audit `ATTENDANCE_NOTE_UPDATED`.
- **200:** `{ "data": { "attendanceId", "sessionId", "memberId", "coachNote" } }`.
- Lỗi: 400 `VALIDATION_ERROR`; 401; 403; 404 `NOT_FOUND` / `MEMBER_NOT_IN_SESSION`; 422 `ATTENDANCE_NOT_REVIEWED`, `SESSION_NOT_STARTED`, `SESSION_CANCELLED`.

## Kết quả Academy / kiểm tra (ATD-03)

Buổi Academy (loại `ACADEMY`) và buổi kiểm tra (`is_exam`) không cộng điểm buổi khi Coach xác nhận Đạt (cảnh báo `ACADEMY_POINTS_PENDING`). Điểm đến từ **kết quả kiểm tra** do Coach ghi sau đó.

| API | Đường dẫn | Ai gọi |
|---|---|---|
| Ghi kết quả một học viên | `PUT /coach/sessions/:sessionId/attendances/:memberId/academy-result` | Coach của buổi (`COACH`, `HEAD_COACH`) |
| Ghi kết quả nhiều học viên | `POST /coach/sessions/:sessionId/academy-results/bulk` | Coach của buổi |

```json
{ "passed": true, "note": "Đòn chân tốt" }
```

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `passed` | boolean | có | `true` = Đạt, `false` = Không đạt |
| `note` | string | không | Tối đa 500 ký tự, được trim. Bỏ qua field thì giữ ghi chú cũ, gửi `""` thì xoá. Lưu ở `attendances.academy_note` |

Hàng loạt: `{ "results": [{ "memberId": "…", "passed": true, "note": "…" }, …] }`, 1–100 học viên, không trùng. Mỗi học viên một kết quả riêng. Phản hồi có `results[]` đúng thứ tự gửi (`outcome` là `RECORDED` hoặc `SKIPPED` kèm `error`) và `summary: { total, recorded, skipped }`. Học viên bị bỏ qua (`MEMBER_NOT_IN_SESSION`, `ACADEMY_NOT_CONFIRMED`, `ACADEMY_RESULT_FINAL`) không đổi gì, những người khác vẫn được lưu; lỗi khác (buổi không phải của mình, chưa bắt đầu, đã huỷ, không phải buổi Academy) làm cả lô thất bại.

**200** (một học viên; bulk trả cùng dạng trong `results[].result`)

```json
{ "data": {
  "attendanceId": "…", "sessionId": "…", "memberId": "…",
  "academyResult": "PASS", "academyNote": "Đòn chân tốt",
  "dpAwarded": 70, "marksAwarded": 25,
  "academyDp": 70, "academyMarks": 25,
  "warnings": []
} }
```

- `dpAwarded`, `marksAwarded`: tổng của cả buổi (xác nhận, thái độ và Academy, sau trần tháng). `academyDp`, `academyMarks`: phần **lần gọi này** vừa cộng (0 khi gửi lặp hoặc Không đạt).
- **Điều kiện:** buổi của chính Coach, đã bắt đầu, chưa huỷ, là buổi Academy hoặc buổi kiểm tra; học viên thuộc buổi và đã được xác nhận **Đạt** (`CONFIRMED_PASS`).
- **Đạt:** cộng `points.academy_pass_dp` (70 DP) và `points.academy_pass_marks` (25 Marks) qua sổ cái, nguồn `ACADEMY`, khoá `academy:<attendanceId>`, chịu trần tháng. Không cộng thêm điểm đúng giờ hay hoàn thành vì mức này đã là tổng của buổi Academy. Học viên nhận thông báo `SESSION_COMPLETED` kèm số DP.
- **Đạt là cuối cùng:** gửi lại Đạt trả 200, không cộng thêm (chỉ ghi chú mới được lưu); đổi Đạt thành Không đạt trả 409 `ACADEMY_RESULT_FINAL`, quản trị viên điều chỉnh điểm.
- **Không đạt:** không cộng điểm, học viên nhận thông báo `ACADEMY_FAILED` (một lần). Không đạt **sửa được thành Đạt** (thi lại), lúc đó mới cộng điểm.
- **Buổi bị giới hạn một buổi mỗi ngày:** nếu lần xác nhận không được tính (`DAILY_LIMIT_REACHED`) thì kết quả vẫn được ghi nhưng không cộng điểm, kèm cảnh báo `DAILY_LIMIT_REACHED`.
- Mỗi thay đổi ghi audit `ACADEMY_RESULT_RECORDED` (trước/sau, lý do) và phát event nội bộ `ACADEMY_RESULT_RECORDED` đúng một lần cho mỗi thay đổi kết quả.
- `GET /coach/sessions/:id/roster` trả `academyResult` (`PASS`, `FAIL` hoặc `null`) cho từng học viên.

| HTTP | `code` | Khi nào |
|---|---|---|
| 400 | `VALIDATION_ERROR` | `passed` thiếu hoặc không phải boolean, ghi chú quá 500 ký tự, id không phải UUID, danh sách rỗng, quá 100 hoặc trùng |
| 401 / 403 | `UNAUTHORIZED` / `FORBIDDEN` | Chưa đăng nhập / không phải Coach |
| 404 | `NOT_FOUND` | Buổi không tồn tại hoặc của Coach khác |
| 404 | `MEMBER_NOT_IN_SESSION` | Học viên không thuộc buổi |
| 409 | `ACADEMY_RESULT_FINAL` | Đã Đạt, không đổi thành Không đạt |
| 422 | `SESSION_NOT_ACADEMY` | Buổi thường |
| 422 | `ACADEMY_NOT_CONFIRMED` | Học viên chưa được xác nhận Đạt (chưa chấm, vắng hoặc chưa đạt ngưỡng) |
| 422 | `SESSION_NOT_STARTED` / `SESSION_CANCELLED` | Chưa đến giờ / buổi đã huỷ |

## Hạn mức thái độ của Coach (ATD-04)

`GET /coach/attitude-quota` (Coach): cho biết Coach còn bao nhiêu lượt trao điểm thái độ. Giới hạn lấy từ `points.coach_attitude_limit_per_day` (12) và `points.coach_attitude_limit_per_month` (120); ngày và tháng tính theo giờ Việt Nam.

```json
{ "data": {
  "date": "2026-11-02",
  "day": { "limit": 12, "used": 3, "remaining": 9 },
  "month": { "limit": 120, "used": 50, "remaining": 70 }
} }
```

- `used` đếm các lần Coach này đã trao thái độ (không tính của Coach khác). `remaining = max(0, limit - used)`: hạ giới hạn xuống thấp hơn số đã dùng thì `remaining` là 0.
- Khi `day.remaining` hoặc `month.remaining` bằng 0, trao thái độ vẫn lưu đánh giá nhưng trả cảnh báo `COACH_ATTITUDE_LIMIT`.

## Màn hình trong app (ATT-09 → ATT-16)

| Màn | Đường dẫn | Dùng API |
|---|---|---|
| Coach, tab Hôm nay: "Hôm nay" và "Lịch tuần" | `/coach/today` | `GET /coach/sessions?view=day|week` |
| Coach, buổi tập: danh sách, lọc, chọn nhiều, form đánh giá, sửa ghi chú | `/coach/sessions/:id?date=` | `GET .../roster`, `PUT .../attendances/:memberId`, `POST .../bulk`, `PUT .../note` |
| Coach, tab Lịch sử | `/coach/history` | `GET /coach/attendance-history` |
| Học viên, Nhật ký tập luyện (mở từ Hồ sơ) | `/student/work-log` | `GET /me/work-log` |
| Học viên, "Kết quả buổi tập" trong chi tiết buổi | `/student/sessions/:id` | `GET /me/work-log?from=&to=` (ngày của buổi) |

- Trước giờ bắt đầu và với buổi đã huỷ, app không cho đánh giá (máy chủ vẫn là nơi quyết định cuối cùng).
- Học viên chưa check-in chỉ chọn được "Vắng mặt". Buổi đã Đạt chỉ sửa được ghi chú.
- Chấm hàng loạt luôn hỏi xác nhận; học viên bị bỏ qua và cảnh báo được liệt kê sau khi lưu.

### Buổi Academy / kiểm tra và hạn mức thái độ (ATD-04, ATD-05, ATD-08)

Buổi Academy hoặc buổi kiểm tra trên màn Coach (`/coach/sessions/:id?date=`) chia hai tab; buổi thường không đổi.

**Tab "Điểm danh"**: thẻ đầu buổi kiểu áp phích võ đài (vòng tiến độ, giáo án, ba ô Đăng ký / Check-in / Đã chấm), hai bộ lọc "Tất cả" / "Chờ" cùng nút "Chọn nhiều", và mỗi học viên một dòng gọn (vạch màu theo trạng thái, tên, giờ check-in, một nhãn). Chạm vào dòng để đánh giá; học viên đang chờ có nhãn "Chấm ngay" khi buổi đã mở đánh giá. Phong cách này chỉ dùng cho buổi Academy / kiểm tra (`exam_widgets.dart`).

**Tab "Kết quả"**: chỉ liệt kê học viên đã được xác nhận Đạt.

- Mỗi người có hai ô "Đạt" / "Không đạt"; chạm lại ô vừa chọn để bỏ chọn. Người đã Không đạt được chọn sẵn kết quả cũ, chọn "Đạt" khi thi lại đạt. Người đã Đạt bị khoá.
- Chọn xong mới hiện "Thêm ghi chú" (tối đa 500 ký tự). Để trống thì ghi chú cũ được giữ.
- Một nút "Lưu kết quả (n)", có hỏi xác nhận vì Đạt là cuối cùng, dùng `POST .../academy-results/bulk` cho một hay nhiều người. Lỗi giữ nguyên lựa chọn; học viên bị bỏ qua và cảnh báo được liệt kê sau khi lưu. Lựa chọn chưa lưu vẫn còn khi đổi tab.
- Trước giờ bắt đầu và với buổi đã huỷ, tab chỉ hiện lý do và kết quả đã ghi.

App không gọi `PUT .../academy-result` (một học viên); endpoint vẫn dùng được.

Form đánh giá (một học viên và nhiều học viên) đọc `GET /coach/attitude-quota` và hiện "Còn X/Y lượt hôm nay · Z/W lượt tháng này". Hết lượt thì công tắc "Thưởng điểm thái độ" bị khoá kèm lời giải thích; đánh giá vẫn lưu được. Không đọc được hạn mức thì công tắc vẫn dùng bình thường và máy chủ quyết định.
