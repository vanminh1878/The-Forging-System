# Bảng xếp hạng DP theo năm (LB-02, LB-04 đến LB-07)

Base URL `/api/v1`. Header `X-Tenant-Code`, `Authorization: Bearer <token>`. Học viên (M) và mọi staff (S) đều gọi được; không có quyền thì 403.

## GET /leaderboard/dp

Bảng xếp hạng DP của một mùa giải (một năm dương lịch, theo giờ Việt Nam).

| Query | Kiểu | Mặc định | Ghi chú |
|---|---|---|---|
| year | int 2000-2200 | năm hiện tại | Năm của mùa giải |
| top | int 1-50 | 10 | Lấy đến **vị trí** này (không phải số dòng) |

```json
{
  "data": {
    "season": { "year": 2026, "startsAt": "2025-12-31T17:00:00.000Z", "endsAt": "2026-12-31T17:00:00.000Z", "status": "ACTIVE" },
    "top": 10,
    "totalRanked": 37,
    "items": [
      { "position": 1, "memberId": "6b1f…", "fullName": "Nguyễn Văn A", "avatarUrl": null,
        "rank": { "code": "THE_FORGED", "name": "Người được tôi luyện" }, "dpTotal": 5120, "isMe": false },
      { "position": 2, "memberId": "9c2d…", "fullName": "Trần Thị B", "avatarUrl": null,
        "rank": { "code": "THE_DISCIPLINED", "name": "Người có kỷ luật" }, "dpTotal": 4300, "isMe": true },
      { "position": 2, "memberId": "a41e…", "fullName": "Lê Văn C", "avatarUrl": null,
        "rank": null, "dpTotal": 4300, "isMe": false }
    ],
    "me": { "position": 2, "dpTotal": 4300 }
  }
}
```

- `status`: `UPCOMING` (chưa bắt đầu, `items` rỗng), `ACTIVE`, `CLOSED`. Mùa đã đóng vẫn trả bảng tính lại từ sổ DP.
- `totalRanked`: số học viên có DP trong mùa (cả bảng, không chỉ top).
- `me`: chỗ đứng của chính học viên đang xem, **kể cả khi ngoài top**. `null` với staff và với học viên chưa có DP trong mùa hoặc đã ngừng hoạt động. `isMe` đánh dấu dòng của mình trong `items`.
- `rank`: hạng hiện tại của học viên (không phải hạng lúc cuối mùa), `null` nếu chưa có.

### Quy tắc tính

- **DP năm** = tổng `dpAmount` của các giao dịch `POSTED` có `occurredAt` trong `[startsAt, endsAt)`. Không tính số dư đầu kỳ (`OPENING`). Điều chỉnh tay (`MANUAL_ADJUSTMENT`), thưởng Rank Trial, thử thách... đều tính.
- **Đảo giao dịch:** dòng `REVERSAL` được tính vào mùa của giao dịch gốc, không phải mùa lúc đảo. Cộng nhầm rồi đảo sau Tết vẫn triệt tiêu đúng trong năm cũ.
- **Học viên được xếp hạng:** đang hoạt động (`ACTIVE`) và tạm khóa (`FROZEN`, ví dụ đã hết gói); ngừng hoạt động (`INACTIVE`) và tài khoản đã gộp trùng không có trong bảng.
- **Đồng hạng:** cùng DP thì cùng vị trí, vị trí kế tiếp nhảy cách (1, 2, 2, 4). Cùng vị trí xếp theo tên rồi theo id. Đồng hạng ở vị trí cuối của `top` thì lấy hết, nên `items` có thể dài hơn `top`.
- Học viên có DP ròng ≤ 0 không có trong bảng.

### Lỗi

| Mã | HTTP | Khi nào |
|---|---|---|
| `LEADERBOARD_SEASON_NOT_FOUND` | 404 | Chưa có mùa giải của năm yêu cầu |
| `VALIDATION_ERROR` | 400 | `year` / `top` sai kiểu hoặc ngoài khoảng |

## Mùa giải và phần thưởng (LB-04) - chỉ admin (A)

Mỗi mùa là một năm dương lịch theo giờ Việt Nam; ngày bắt đầu, kết thúc và trạng thái do hệ thống đặt, admin chỉ nhập phần thưởng.

### GET /admin/leaderboard/seasons

Mọi mùa giải, mới nhất trước.

```json
{
  "data": [
    { "id": "0f6a…", "year": 2026, "startsAt": "2025-12-31T17:00:00.000Z", "endsAt": "2026-12-31T17:00:00.000Z",
      "status": "ACTIVE", "closedAt": null,
      "prizes": { "top1": "Găng tay Rival", "top2": "Túi đấm", "top3": "Áo HVP", "top10": null },
      "winnersCount": 0, "pendingCount": 0 }
  ]
}
```

`winnersCount` là số người trúng thưởng đã lưu khi chốt mùa, `pendingCount` là số người chưa nhận quà.

### PUT /admin/leaderboard/seasons/:year

Đặt phần thưởng của mùa. Mùa của **năm nay** (`ACTIVE`) hoặc **năm sau** (`UPCOMING`) chưa có thì được tạo luôn.

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| prizes.top1, top2, top3 | string 1-200 hoặc null | có | Phần thưởng hạng 1, 2, 3 |
| prizes.top10 | string 1-200 hoặc null | có | Phần thưởng **mỗi người** ở hạng 4 đến 10 |
| reason | string 3-500 | có | Lý do, ghi vào audit |

Chuỗi được cắt khoảng trắng hai đầu. Trả về mùa giải như trên. Gửi lại đúng phần thưởng đang có thì không đổi gì và không ghi audit.
Mỗi lần đổi ghi audit `LEADERBOARD_SEASON_CONFIG` (giá trị cũ, giá trị mới, lý do).

| Mã | HTTP | Khi nào |
|---|---|---|
| `LEADERBOARD_SEASON_YEAR_INVALID` | 422 | Tạo mùa không phải năm nay hoặc năm sau |
| `LEADERBOARD_SEASON_CLOSED` | 409 | Mùa đã chốt, phần thưởng không sửa được |
| `VALIDATION_ERROR` | 400 | Thiếu field, quá độ dài, thừa khóa trong `prizes` |

## Chốt mùa cuối năm (LB-05)

Job `leaderboard-close` ("Chốt mùa bảng xếp hạng DP") chạy **00:20 hằng ngày** theo `APP_TIMEZONE`; admin chạy tay được qua [`POST /admin/batch-jobs/leaderboard-close/run`](batch.md). Mỗi lần chạy, trong một transaction:

1. Với mỗi mùa đã qua `endsAt` mà chưa đóng: tính bảng theo đúng quy tắc của `GET /leaderboard/dp`, lưu mọi người có **hạng 1 đến 10** (đồng hạng 10 thì lấy hết) kèm DP và tên phần thưởng tại thời điểm đó, chuyển mùa sang `CLOSED`, ghi audit `LEADERBOARD_SEASON_CLOSED`.
2. Bảo đảm năm hiện tại có mùa `ACTIVE`: tạo mới (chưa có phần thưởng) hoặc kích hoạt mùa `UPCOMING` admin đã chuẩn bị.

- Chạy lại không tạo trùng. Nếu server tắt vào ngày 1/1, lần chạy kế tiếp sẽ chốt bù.
- Danh sách trúng thưởng tính theo **trạng thái học viên lúc chạy**: ai đã `INACTIVE` lúc đó thì không có.
- DP được ghi sổ từ 00:00 ngày 1/1 tính cho mùa mới, kể cả khi buổi tập diễn ra trong năm cũ. Dòng đảo giao dịch ghi sau khi chốt không đổi danh sách đã lưu.

## Thông báo khi chốt mùa (LB-06)

| event | Người nhận | Nội dung | `payload` |
|---|---|---|---|
| `LEADERBOARD_TOP` | từng học viên trúng thưởng (hộp thư và push) | mẫu sửa được; biến `{year}`, `{position}`, `{dp}`, `{prize}` | `{ "seasonYear": 2026 }` |
| `LEADERBOARD_CLOSED` | hộp thư admin (kèm push) | số người trúng thưởng và số người chưa có phần thưởng | không |

- Mỗi học viên nhận một lần cho mỗi mùa. Tắt mẫu `LEADERBOARD_TOP` thì học viên không nhận, admin vẫn nhận.
- Hạng chưa cấu hình phần thưởng thì `{prize}` là "sẽ được thông báo sau".

## Trúng thưởng và trao quà (LB-07) - chỉ admin (A)

### GET /admin/leaderboard/seasons/:year/winners

`{ "season": <như GET /admin/leaderboard/seasons>, "items": [...] }`. Mùa chưa chốt thì `items` rỗng. Xếp theo hạng, cùng hạng theo tên.

```json
{
  "id": "9b0e…", "memberId": "6b1f…", "fullName": "Nguyễn Văn A", "avatarUrl": null, "phone": "0911000001",
  "position": 1, "dpTotal": 5120, "prize": "Găng tay Rival",
  "prizeStatus": "PENDING", "awardedAt": null, "awardedBy": null, "awardedByName": null, "note": null
}
```

`prizeStatus`: `PENDING` (chờ trao), `AWARDED` (đã trao), `CANCELLED` (đã hủy; chưa có API nào tạo trạng thái này).

### POST /admin/leaderboard/winners/:winnerId/award

Body `{ "note": "Đã trao tại quầy Quận 1" }` (bắt buộc, 3-500 ký tự; đồng thời là lý do trong audit). Trả về người trúng thưởng như trên và ghi audit `LEADERBOARD_PRIZE_AWARDED`.
Gọi lại cho phần thưởng **đã trao** trả 200 với dữ liệu cũ (giữ người trao, giờ trao, ghi chú lần đầu), không ghi audit. Không có API hoàn tác.

| Mã | HTTP | Khi nào |
|---|---|---|
| `LEADERBOARD_SEASON_NOT_FOUND` | 404 | Không có mùa của năm đó |
| `LEADERBOARD_WINNER_NOT_FOUND` | 404 | Không có người trúng thưởng đó |
| `LEADERBOARD_PRIZE_CANCELLED` | 409 | Phần thưởng đã bị hủy |
| `VALIDATION_ERROR` | 400 | `note` thiếu hoặc sai độ dài, id không phải uuid |

## Kết quả mùa giải cho học viên (dùng cho LB-10) - M và S

### GET /leaderboard/seasons

Các mùa `ACTIVE` và `CLOSED`, mới nhất trước: `year`, `startsAt`, `endsAt`, `status`, `closedAt`, `prizes`. Mùa admin chuẩn bị trước (`UPCOMING`) không hiện.

### GET /leaderboard/seasons/:year/winners

```json
{
  "data": {
    "season": { "year": 2026, "status": "CLOSED", "closedAt": "2026-12-31T17:20:00.000Z",
      "startsAt": "…", "endsAt": "…", "prizes": { "top1": "…", "top2": "…", "top3": "…", "top10": "…" } },
    "items": [ { "position": 1, "memberId": "6b1f…", "fullName": "Nguyễn Văn A", "avatarUrl": null,
      "dpTotal": 5120, "prize": "Găng tay Rival", "isMe": false } ],
    "me": { "position": 4, "dpTotal": 3100, "prize": "Băng quấn tay", "prizeStatus": "PENDING" }
  }
}
```

- Danh sách là bản **đã lưu lúc chốt**, không tính lại. Mùa chưa chốt: `items` rỗng.
- Không trả số điện thoại, ghi chú hay người trao. `prizeStatus` chỉ có trong `me` của chính người đó.
- `me` = `null` với staff và học viên không trúng thưởng.
- `LEADERBOARD_SEASON_NOT_FOUND` (404) khi không có mùa hoặc mùa còn `UPCOMING`.
