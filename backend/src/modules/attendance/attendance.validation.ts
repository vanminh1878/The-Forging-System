import { z } from 'zod';

const PRESENT_MESSAGE = 'Vui lòng chọn có mặt hoặc vắng.';
const PERCENT_MESSAGE = 'Vui lòng nhập % hoàn thành từ 0 đến 100.';
const REASON_MESSAGE = 'Vui lòng nhập lý do (tối đa 200 ký tự).';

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
  note: z.string().trim().max(500, 'Ghi chú tối đa 500 ký tự.').optional(),
};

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
