# RT-05..08 — Rank Trial: hàng chờ chấm và phê duyệt (mobile)

## Entry point

| Vai trò | Đường vào | Route |
|---|---|---|
| Coach / Head Coach | tab **Rank Trial** | `/coach/rank-trial`, chi tiết `/coach/rank-trial/:id` |
| Admin / Super Admin | **Cấu hình** → **Điểm & hạng** → **Duyệt Rank Trial** | `/admin/settings/rank-trials`, chi tiết `/admin/settings/rank-trials/:id` |

Code: `mobile/lib/features/rank_trial/` (một bộ màn dùng chung, khác nhau theo `RankTrialAudience`).

## API

| Method | Path | Dùng ở |
|---|---|---|
| GET | `/rank-trials?status=OPEN&approverRole=&page=&limit=20` | hàng chờ |
| GET | `/rank-trials/:id` | chi tiết |
| POST | `/rank-trials/:id/decision` `{result: PASS\|FAIL, note?}` | Đạt / Không đạt |

## Quyền

- Hạng 6 do Coach chấm, hạng 7 do Admin duyệt (migration `0003_rank_rules_v4`).
- Coach chỉ thấy trial do Coach chấm; Head Coach thấy thêm trial của Head Coach; Admin thấy và chấm được tất cả.
- Coach mở trial của Admin nhận 403. Backend là nơi quyết định; app chỉ ẩn nút để tránh chắc chắn bị từ chối.
- Coach **không** có luồng "đề xuất" cho hạng 7: `canDecideTrial` trả 403 trước đó.

## Chức năng

- Danh sách mới nhất trước, phân trang server 20 dòng/trang, kéo để tải lại.
- Admin mặc định lọc **Chờ Admin duyệt** (`approverRole=ADMIN`); chọn **Tất cả** để thấy cả trial của coach.
- Chi tiết: hạng đăng ký, hạng và DP lúc gửi, số tháng ở hạng, người duyệt; trial đã xử lý chỉ đọc.
- **Ghi chú** không bắt buộc, tối đa 500 ký tự (đếm như API, emoji tính 2), được trim.
- Đạt / Không đạt đều có bước xác nhận; đang gửi thì khoá nút và chặn quay lại.
- Lỗi 409 `TRIAL_ALREADY_DECIDED`, 422 `GATES_NOT_MET`, 403: hiện thông báo của server rồi tải lại trial.

## Giới hạn

- Response không có mã học viên, ảnh, chi nhánh.
- Số tháng ở hạng và DP là ảnh chụp lúc học viên gửi yêu cầu; điều kiện được kiểm lại ở server khi chấm Đạt.
- Ghi chú của người chấm chưa được gửi tới học viên.
