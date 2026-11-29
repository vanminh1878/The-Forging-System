import { sql } from '../../db/sql';

export interface CountedCourse {
  courseId: string;
  courseName: string;
  totalLessons: number;
}

export interface ProgressRow {
  id: string;
  lessonsCompleted: number;
}

export class CourseProgressRepository {
  /**
   * The course a session counts towards: the one unlocked by the package it was charged to, else the
   * one of its class. Null when there is neither, or the package is a trial / short one.
   */
  courseFor(
    sessionId: string,
    membershipId: string | null,
    shortDays: number,
  ): Promise<CountedCourse | null> {
    return sql.one(
      `SELECT c.id AS course_id, c.name AS course_name, c.total_lessons
         FROM sessions s
         LEFT JOIN classes cl ON cl.id = s.class_id
         LEFT JOIN memberships ms ON ms.id = $2
         LEFT JOIN package_types pt ON pt.id = ms.package_type_id
         JOIN courses c ON c.id = COALESCE(pt.unlocks_course_id, cl.course_id)
        WHERE s.id = $1 AND NOT COALESCE(pt.is_trial OR pt.duration_days <= $3, false)`,
      [sessionId, membershipId, shortDays],
    );
  }

  /** Adds one lesson to the open enrolment, creating it on the first one. Null when it is already completed. */
  advance(input: {
    memberId: string;
    courseId: string;
    membershipId: string | null;
    totalLessons: number;
    at: Date;
  }): Promise<ProgressRow | null> {
    return sql.one(
      `INSERT INTO course_enrollments AS e (tenant_id, member_id, course_id, membership_id, lessons_completed, started_at)
       VALUES (current_setting('app.current_tenant_id')::uuid, $1, $2, $3, 1, $5)
       ON CONFLICT (member_id, course_id) WHERE status <> 'DROPPED'
       DO UPDATE SET lessons_completed = LEAST(e.lessons_completed + 1, $4::int),
                     membership_id = COALESCE(EXCLUDED.membership_id, e.membership_id), updated_at = $5
               WHERE e.status = 'IN_PROGRESS'
       RETURNING e.id, e.lessons_completed`,
      [input.memberId, input.courseId, input.membershipId, input.totalLessons, input.at],
    );
  }

  complete(enrollmentId: string, confirmedBy: string, at: Date): Promise<number> {
    return sql.exec(
      `UPDATE course_enrollments SET status = 'COMPLETED', completed_at = $3, confirmed_by = $2, updated_at = $3
        WHERE id = $1`,
      [enrollmentId, confirmedBy, at],
    );
  }
}
