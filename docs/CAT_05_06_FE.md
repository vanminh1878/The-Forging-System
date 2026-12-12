# CAT-05 / CAT-06 — Admin: giáo án (khóa học và bài học)

## Entry point

Đăng nhập Admin → tab **Đào tạo**. Tab này có hai mục con (cùng kiểu với tab "Lịch tập" của học viên):

- **Lớp học**: danh sách lớp (CLS-06), không đổi.
- **Giáo án** (CAT-05): danh sách khóa học (BOOK I..V). Chạm một khóa để xem các bài học của khóa đó.

Route đẩy toàn màn hình (ngoài shell):

| Màn | Đường dẫn |
| --- | --- |
| Bài học của một khóa (CAT-05) | `/admin/training/courses/:courseId` |
| Thêm bài học (CAT-06) | `/admin/training/courses/:courseId/lessons/create` |
| Sửa bài học (CAT-06) | `/admin/training/courses/:courseId/lessons/:lessonNo/edit` |

## Chức năng

- Danh sách khóa: tên, mô tả, số tuần, số bài. Rỗng thì có `EmptyState`, lỗi thì có nút "Thử lại", kéo xuống để làm mới.
- Màn khóa học: bài gom theo tuần ("Chưa xếp tuần" nằm cuối), hiển thị cả bài **Nâng cao** (học viên gói 1 tháng không thấy). Chip Kiểm tra / Tốt nghiệp / Nâng cao.
  Khóa chưa có bài thì có nút "Thêm bài học".
- Menu "…" mỗi bài: **Sửa bài học**, **Xóa bài học** (chữ đỏ). Chạm vào bài cũng mở form sửa.
- Xóa có hộp thoại xác nhận (nút đỏ). Sau khi xóa, danh sách khóa, màn khóa và giáo án của học viên/lớp học được tải lại.

## Form bài học

| Field | Bắt buộc | Giới hạn | Ghi chú |
| --- | --- | --- | --- |
| Tên bài học | có (`*`) | 1–200 ký tự sau trim | tự focus khi mở form |
| Số bài | khi tắt "Tự đánh số tiếp theo" | 1–999 (3 chữ số) | chỉ khi tạo; khi sửa chỉ hiển thị, không đổi được |
| Phụ đề | không | ≤ 200 | |
| Tuần | không | 1–52 (chỉ nhập số) | bỏ trống nghĩa là chưa xếp tuần |
| Mục tiêu | không | ≤ 2000 | nhiều dòng |
| Giáo án buổi tập | không | ≤ 4000 | mỗi dòng một bước, ghi vào `content.drills` |
| Bài kiểm tra / tốt nghiệp / nâng cao | không | công tắc | |

Quy tắc hiển thị lỗi: chỉ báo lỗi khi rời field hoặc khi bấm lưu (không báo khi đang gõ lần đầu), lỗi hiện ngay dưới field, bấm lưu thì focus field lỗi đầu tiên, lỗi không xóa dữ liệu đã nhập.
Nút lưu bị khóa và hiện "Đang xử lý…" trong lúc gửi nên không gửi đúp.

`content` là JSON tự do. Form chỉ sửa `drills`; các khóa khác trong `content` được giữ nguyên khi lưu. Nếu không đụng tới ô "Giáo án buổi tập" thì `content` không bị ghi lại.
Khi sửa chỉ gửi các field đã đổi (PATCH). Không đổi gì thì không gọi API và báo "Chưa có thay đổi nào để lưu."

## API phụ thuộc (không đổi backend)

```http
GET    /api/v1/courses                                  # mọi user đăng nhập; staff nhận progress = null
GET    /api/v1/courses/:courseId                        # admin thấy cả bài nâng cao
GET    /api/v1/courses/:courseId/lessons/:lessonNo      # nạp form sửa
POST   /api/v1/admin/courses/:courseId/lessons          # ADMINS
PATCH  /api/v1/admin/courses/:courseId/lessons/:lessonNo
DELETE /api/v1/admin/courses/:courseId/lessons/:lessonNo
```

Ý nghĩa nghiệp vụ lấy từ `backend/src/modules/courses/course.service.ts` và `backend/tests/integration/courses-admin.test.ts`:

- **Xóa mềm**: gắn `deleted_at`. Học viên và API không còn thấy bài; sửa hoặc xóa lại bài đã xóa trả 404. Dòng dữ liệu vẫn còn để các buổi/điểm danh đã trỏ tới bài đó không bị hỏng.
- **Đánh số**: số của bài đã xóa vẫn bị giữ. Tạo mà không gửi số thì lấy số lớn nhất + 1 (tính cả bài đã xóa). Gửi đúng số của một bài đã xóa thì **khôi phục chính dòng đó**. Gửi số đang dùng thì lỗi 409 `LESSON_EXISTS` (app hiện dưới ô "Số bài").
- `courses.total_lessons` tự đồng bộ sau khi thêm hoặc xóa. Giáo án của lớp đọc theo khóa nên chỉ hiện bài còn sống.
- Backend ghi audit (`LESSON_CREATE/UPDATE/DELETE/RESTORE`) nhưng API **không nhận lý do**, nên app không hỏi lý do.

## Giới hạn đã biết

- Không có API tạo/sửa/xóa khóa học, đổi số thứ tự bài hoặc xem danh sách bài đã xóa. Muốn khôi phục bài phải biết số bài (công tắc "Tự đánh số tiếp theo" tắt, nhập đúng số).
- Xóa bài không tính lại `lessons_completed` của học viên đã học: tiến độ có thể dừng dưới 100% (hành vi hiện có của backend).
- Ô nhập giới hạn theo số ký tự hiển thị của Flutter (emoji tính là 1), còn backend đếm theo đơn vị UTF-16 (emoji tính là 2). Form tự kiểm lại bằng cách đếm của backend khi bấm lưu, nên một tên rất nhiều emoji sẽ bị báo lỗi "tối đa 200 ký tự" ngay trong form thay vì lỗi 400.
- Route học viên `StudentPaths.lessonPattern` vẫn là trang giữ chỗ (ngoài phạm vi task này).

## Cấu trúc

```text
mobile/lib/features/courses/
  domain/lesson_input.dart            # LessonInput, LessonPatch, lessonPatch()
  domain/lesson_rules.dart            # giới hạn, validator, drills <-> content
  domain/course_admin_repository.dart # tách riêng với CourseRepository của học viên
  data/course_admin_repository_impl.dart
  presentation/admin/admin_courses_tab.dart
  presentation/admin/admin_course_screen.dart
  presentation/admin/admin_lesson_form_screen.dart
  presentation/admin/admin_course_providers.dart
```

## Kiểm tra

```sh
flutter analyze
flutter test test/features/courses
flutter test
```

Test gồm: quy tắc và biên field (`lesson_rules_test.dart`), path/method/body và lỗi 403/404/409 của repository (`course_admin_repository_test.dart`),
màn hình danh sách/xóa/form (`admin_courses_screens_test.dart`). Quyền 401/403 phía server đã có trong `backend/tests/integration/courses-admin.test.ts`.
