import { DomainEvents, eventBus } from '../../common/events/event-bus';
import { clock } from '../../common/utils/clock';
import type { AttendanceConfirmedEvent, CourseCompletedEvent } from '../../shared/events';
import type { AuditService } from '../audit/audit.service';
import type { CourseProgressRepository } from './course-progress.repository';
import { SHORT_PACKAGE_MAX_DAYS } from './course.service';

/** ATT-06: every confirmed session is one lesson of the learner's course ("khóa"). */
export class CourseProgressService {
  constructor(
    private readonly repo: CourseProgressRepository,
    private readonly audit: AuditService,
  ) {}

  /** Completing the last lesson closes the enrolment and emits COURSE_COMPLETED (course gate of the ranks). */
  async recordConfirmedAttendance(event: AttendanceConfirmedEvent): Promise<void> {
    const course = await this.repo.courseFor(event.sessionId, event.membershipId, SHORT_PACKAGE_MAX_DAYS);
    if (!course || course.totalLessons <= 0) return;

    const now = clock.now();
    const progress = await this.repo.advance({
      memberId: event.memberId,
      courseId: course.courseId,
      membershipId: event.membershipId,
      totalLessons: course.totalLessons,
      at: now,
    });
    if (!progress) return;

    const completed = progress.lessonsCompleted >= course.totalLessons;
    if (completed) await this.repo.complete(progress.id, event.confirmedBy, now);
    await this.audit.record({
      actorId: event.confirmedBy,
      action: completed ? 'COURSE_COMPLETED' : 'COURSE_PROGRESS_UPDATED',
      entityType: 'COURSE_ENROLLMENT',
      entityId: progress.id,
      after: {
        memberId: event.memberId,
        courseId: course.courseId,
        lessonsCompleted: progress.lessonsCompleted,
        totalLessons: course.totalLessons,
        attendanceId: event.attendanceId,
      },
      reason: 'Coach xác nhận hoàn thành buổi tập',
    });
    if (completed) {
      await eventBus.emit(DomainEvents.COURSE_COMPLETED, {
        memberId: event.memberId,
        courseId: course.courseId,
        courseName: course.courseName,
        enrollmentId: progress.id,
      } satisfies CourseCompletedEvent);
    }
  }
}
