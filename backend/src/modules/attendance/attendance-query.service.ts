import { pageMeta } from '../../common/http/pagination';
import type { Page } from '../../common/http/pagination';
import { addDays, startOfLocalDay } from '../../common/utils/time';
import type { AttendanceQueryRepository, HistoryRow, PeriodFilter } from './attendance-query.repository';

export interface PeriodQuery {
  /** Local calendar dates, both included. */
  from?: string;
  to?: string;
  status?: string;
}

/** Local dates to the half-open instant range the queries filter on. */
const periodOf = (q: PeriodQuery): PeriodFilter => ({
  from: q.from ? startOfLocalDay(q.from) : null,
  until: q.to ? startOfLocalDay(addDays(q.to, 1)) : null,
  status: q.status ?? null,
});

const toHistoryItem = (r: HistoryRow) => ({
  attendanceId: r.attendanceId,
  session: {
    id: r.sessionId,
    title: r.sessionTitle,
    sessionType: r.sessionType,
    isExam: r.isExam,
    startsAt: r.startsAt,
    branch: { id: r.branchId, name: r.branchName },
  },
  member: { id: r.memberId, memberCode: r.memberCode, fullName: r.memberName, avatarUrl: r.avatarUrl },
  status: r.status,
  completionPercent: r.completionPercent,
  dpAwarded: r.dpAwarded,
  marksAwarded: r.marksAwarded,
  attitudeGranted: r.attitudeGranted,
  attitudeReason: r.attitudeReason,
  coachNote: r.coachNote,
  confirmedAt: r.confirmedAt,
});

export class AttendanceQueryService {
  constructor(private readonly repo: AttendanceQueryRepository) {}

  /** ATT-07: the reviews this coach recorded, newest first; totals cover the whole filter, not the page. */
  async coachHistory(coachId: string, query: PeriodQuery, page: Page) {
    const filter = periodOf(query);
    const [rows, totals] = await Promise.all([
      this.repo.history(coachId, filter, page.limit, page.offset),
      this.repo.historyTotals(coachId, filter),
    ]);
    const { total, ...sums } = totals;
    return { items: rows.map(toHistoryItem), meta: { ...pageMeta(page, total), totals: sums } };
  }
}
