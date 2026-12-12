# RT-05..08 — Rank Trial: hàng chờ chấm và phê duyệt (mobile)

## Entry point

| Vai trò | Đường vào | Route |
|---|---|---|
| Coach / Head Coach | tab **Rank Trial** | `/coach/rank-trial`, chi tiết `/coach/rank-trial/:id` |
| Admin / Super Admin | **Cấu hình** → **Điểm & hạng** → **Duyệt thăng cấp** | `/admin/settings/rank-trials`, chi tiết `/admin/settings/rank-trials/:id` |

Code: `mobile/lib/features/rank_trial/` (một bộ màn dùng chung, khác nhau theo `RankTrialAudience`).

## API

| Method | Path | Dùng ở |
|---|---|---|
| GET | `/rank-trials?status=OPEN&approverRole=&page=&limit=20` | hàng chờ |
| GET | `/rank-trials/:id` | chi tiết |
| GET | `/ranks` | mốc DP và thời gian của hạng thi lên |
| POST | `/rank-trials/:id/decision` `{result: PASS\|FAIL, note?}` | Đạt / Không đạt |

## Quyền

- Hạng 6 do Coach chấm, hạng 7 do Admin duyệt (migration `0003_rank_rules_v4`).
- Coach chỉ thấy trial do Coach chấm; Head Coach thấy thêm trial của Head Coach; Admin thấy và chấm được tất cả.
- Coach mở trial của Admin nhận 403. Backend là nơi quyết định; app chỉ ẩn nút để tránh chắc chắn bị từ chối.
- Coach **không** có luồng "đề xuất" cho hạng 7: `canDecideTrial` trả 403 trước đó.

## Chức năng

- Người chờ lâu nhất đứng đầu (server sắp theo `requested_at` tăng dần), phân trang 20 người/trang, kéo để tải lại.
- Trang đầu: thí sinh số 01 hiện thành thẻ lớn (hạng hiện tại → hạng thi lên, DP so với mốc, số ngày chờ); những người sau là dòng gọn.
- Admin mặc định lọc **Chờ Admin duyệt** (`approverRole=ADMIN`); chọn **Tất cả** để thấy cả thí sinh do Coach chấm.
- Chi tiết: hai hạng đối diện, bảng thí sinh so với yêu cầu (DP, thời gian ở hạng), ngày gửi, người chấm; yêu cầu đã xử lý chỉ đọc.
- Chấm **Đạt** xong hiện màn **Thăng cấp**; chấm **Không đạt** thì báo và về danh sách.
- Số ngày chờ tính theo lịch Việt Nam. Nếu `/ranks` lỗi, màn vẫn dùng được, chỉ thiếu cột yêu cầu.
- **Nhận xét của người chấm** không bắt buộc, tối đa 500 ký tự (đếm như API, emoji tính 2), được trim.
- Đạt / Không đạt đều có bước xác nhận; đang gửi thì khoá nút và chặn quay lại.
- Lỗi 409 `TRIAL_ALREADY_DECIDED`, 422 `GATES_NOT_MET`, 403: hiện thông báo của server rồi tải lại trial.

## Giới hạn

- Response không có mã học viên, ảnh, chi nhánh.
- Số tháng ở hạng và DP là ảnh chụp lúc học viên gửi yêu cầu; điều kiện được kiểm lại ở server khi chấm Đạt.
- Nhận xét của người chấm chưa được gửi tới học viên.
