import { z } from 'zod';
import { PRIZE_MAX_LENGTH, REASON_MAX_LENGTH, REASON_MIN_LENGTH } from './leaderboard.rules';

const PRIZE_MESSAGE = `Phần thưởng phải từ 1 đến ${PRIZE_MAX_LENGTH} ký tự (gửi null nếu chưa có)`;

const requiredText = (min: number, max: number, message: string) =>
  z
    .string({ required_error: message, invalid_type_error: message })
    .trim()
    .min(min, message)
    .max(max, message);

/** A prize is a short text, or null while the academy has not announced one. */
const prizeText = requiredText(1, PRIZE_MAX_LENGTH, PRIZE_MESSAGE).nullable();

export const seasonYear = z.coerce.number().int().min(2000).max(2200);

export const seasonParam = z.object({ year: seasonYear });

export const winnerParam = z.object({ winnerId: z.string().uuid() });

/** The note of a handover; it is also the reason written to the audit trail. */
export const awardBody = z.object({
  note: requiredText(
    REASON_MIN_LENGTH,
    REASON_MAX_LENGTH,
    `Ghi chú phải từ ${REASON_MIN_LENGTH} đến ${REASON_MAX_LENGTH} ký tự`,
  ),
});

export const seasonConfigBody = z.object({
  prizes: z
    .object({ top1: prizeText, top2: prizeText, top3: prizeText, top10: prizeText })
    .strict('Chỉ nhận phần thưởng top1, top2, top3, top10'),
  reason: requiredText(
    REASON_MIN_LENGTH,
    REASON_MAX_LENGTH,
    `Lý do phải từ ${REASON_MIN_LENGTH} đến ${REASON_MAX_LENGTH} ký tự`,
  ),
});
