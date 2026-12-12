import { z } from 'zod';
import { paginationQuery } from '../../common/http/pagination';

const PRESENT_MESSAGE = 'Vui lòng chọn có mặt hoặc vắng.';
const PERCENT_MESSAGE = 'Vui lòng nhập % hoàn thành từ 0 đến 100.';
const REASON_MESSAGE = 'Vui lòng nhập lý do (tối đa 200 ký tự).';
const NOTE_MAX_MESSAGE = 'Ghi chú tối đa 500 ký tự.';
const NOTE_MESSAGE = 'Vui lòng nhập ghi chú (để trống nếu muốn xoá).';
const coachNote = z
  .string({ required_error: NOTE_MESSAGE, invalid_type_error: NOTE_MESSAGE })
  .trim()
  .max(500, NOTE_MAX_MESSAGE);

export const reviewFields = {
  present: z.boolean({ required_error: PRESENT_MESSAGE, invalid_type_error: PRESENT_MESSAGE }),
  completionPercent: z
    .number({ invalid_type_error: PERCENT_MESSAGE })
    .int(PERCENT_MESSAGE)
    .min(0, PERCENT_MESSAGE)
    .max(100, PERCENT_MESSAGE)
    .optional(),
  attitude: z.boolean().optional(),
  attitudeReason: z.string().trim().max(200, REASON_MESSAGE).optional(),
  note: coachNote.optional(),
};

/** ATT-08: the note alone, also after the session was confirmed. An empty text clears it. */
export const noteBody = z.object({ note: coachNote });

interface ReviewShape {
  present: boolean;
  completionPercent?: number;
  attitude?: boolean;
  attitudeReason?: string;
}

/** Rules between fields, shared by the single and the bulk review. */
export function checkReview(body: ReviewShape, ctx: z.RefinementCtx): void {
  const issue = (path: string, message: string) =>
    ctx.addIssue({ code: z.ZodIssueCode.custom, path: [path], message });
  if (body.present && body.completionPercent === undefined) issue('completionPercent', PERCENT_MESSAGE);
  if (!body.present && body.completionPercent !== undefined) {
    issue('completionPercent', 'Học viên vắng thì không nhập % hoàn thành.');
  }
  if (!body.present && body.attitude) issue('attitude', 'Chỉ trao điểm thái độ cho học viên có mặt.');
  if (body.attitude && !body.attitudeReason) issue('attitudeReason', REASON_MESSAGE);
}

export const reviewBody = z.object(reviewFields).superRefine(checkReview);

export type ReviewInput = z.infer<typeof reviewBody>;

const MEMBERS_MESSAGE = 'Chọn từ 1 đến 100 học viên.';

/** One verdict for several learners of the same session (ATT-05). */
export const bulkReviewBody = z
  .object({
    ...reviewFields,
    memberIds: z
      .array(z.string().uuid(), { required_error: MEMBERS_MESSAGE, invalid_type_error: MEMBERS_MESSAGE })
      .min(1, MEMBERS_MESSAGE)
      .max(100, MEMBERS_MESSAGE)
      .refine((ids) => new Set(ids).size === ids.length, 'Danh sách học viên bị trùng.'),
  })
  .superRefine(checkReview);

export type BulkReviewInput = z.infer<typeof bulkReviewBody>;

const DATE_MESSAGE = 'Ngày không hợp lệ (YYYY-MM-DD).';
const calendarDate = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}$/, DATE_MESSAGE)
  .refine((v) => {
    const d = new Date(`${v}T00:00:00Z`);
    return !Number.isNaN(d.getTime()) && d.toISOString().startsWith(v);
  }, DATE_MESSAGE);

/** A page of records within a range of local dates (both ends included). */
const periodQuery = <T extends [string, ...string[]]>(statuses: T) =>
  paginationQuery
    .extend({
      from: calendarDate.optional(),
      to: calendarDate.optional(),
      status: z.enum(statuses).optional(),
    })
    .refine((q) => !q.from || !q.to || q.from <= q.to, {
      path: ['to'],
      message: 'Ngày kết thúc phải từ ngày bắt đầu trở đi.',
    });

export const historyQuery = periodQuery(['CONFIRMED_PASS', 'CONFIRMED_FAIL', 'ABSENT']);

export const workLogQuery = periodQuery(['AWAITING_COACH', 'CONFIRMED_PASS', 'CONFIRMED_FAIL', 'ABSENT']);

const RESULT_MESSAGE = 'Vui lòng chọn Đạt hoặc Không đạt.';
const passedField = z.boolean({ required_error: RESULT_MESSAGE, invalid_type_error: RESULT_MESSAGE });

/** ATD-03: the PASS/FAIL result of one learner of an Academy / exam session. An empty note clears it. */
export const academyResultBody = z.object({ passed: passedField, note: coachNote.optional() });

export type AcademyResultInput = z.infer<typeof academyResultBody>;

const RESULTS_MESSAGE = 'Chọn từ 1 đến 100 học viên.';

/** ATD-08: a result for each learner of an exam session. */
export const bulkAcademyBody = z.object({
  results: z
    .array(
      z.object({
        memberId: z.string().uuid('Học viên không hợp lệ.'),
        passed: passedField,
        note: coachNote.optional(),
      }),
      { required_error: RESULTS_MESSAGE, invalid_type_error: RESULTS_MESSAGE },
    )
    .min(1, RESULTS_MESSAGE)
    .max(100, RESULTS_MESSAGE)
    .refine(
      (items) => new Set(items.map((i) => i.memberId)).size === items.length,
      'Danh sách học viên bị trùng.',
    ),
});

export type BulkAcademyInput = z.infer<typeof bulkAcademyBody>;
