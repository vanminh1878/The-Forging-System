import { Router } from 'express';
import { ArmoryRepository } from './modules/armory/armory.repository';
import { armoryRoutes } from './modules/armory/armory.routes';
import { ArmoryService } from './modules/armory/armory.service';
import { RedemptionRepository } from './modules/armory/redemption.repository';
import { redemptionRoutes } from './modules/armory/redemption.routes';
import { RedemptionService } from './modules/armory/redemption.service';
import { AdminArmoryRepository } from './modules/armory/admin-armory.repository';
import { adminArmoryRoutes } from './modules/armory/admin-armory.routes';
import { AdminArmoryService } from './modules/armory/admin-armory.service';
import { InventoryRepository } from './modules/armory/inventory.repository';
import { inventoryRoutes } from './modules/armory/inventory.routes';
import { InventoryService } from './modules/armory/inventory.service';
import { AuditService } from './modules/audit/audit.service';
import { auditRoutes } from './modules/audit/audit.routes';
import { AuthController } from './modules/auth/auth.controller';
import { AuthRepository } from './modules/auth/auth.repository';
import { authRoutes } from './modules/auth/auth.routes';
import { AuthService } from './modules/auth/auth.service';
import { ChallengeRepository } from './modules/challenges/challenge.repository';
import { challengeRoutes } from './modules/challenges/challenge.routes';
import { ChallengeService } from './modules/challenges/challenge.service';
import { HomeRepository } from './modules/home/home.repository';
import { homeRoutes } from './modules/home/home.routes';
import { HomeService } from './modules/home/home.service';
import { DashboardRepository } from './modules/dashboard/dashboard.repository';
import { dashboardRoutes } from './modules/dashboard/dashboard.routes';
import { DashboardService } from './modules/dashboard/dashboard.service';
import { createOtpSender } from './modules/auth/otp.sender';
import type { OtpSender } from './modules/auth/otp.sender';
import { MemberRepository } from './modules/members/member.repository';
import { memberRoutes } from './modules/members/member.routes';
import { MemberService } from './modules/members/member.service';
import { UserDirectory } from './modules/members/user-directory';
import { notificationRoutes } from './modules/notifications/notification.routes';
import { NotificationRepository } from './modules/notifications/notification.repository';
import { NotificationService } from './modules/notifications/notification.service';
import { createPushProvider } from './modules/notifications/push.provider';
import type { PushProvider } from './modules/notifications/push.provider';
import { PointsRepository } from './modules/points/points.repository';
import { pointsRoutes } from './modules/points/points.routes';
import { PointsService } from './modules/points/points.service';
import type { PointsAwardedEvent } from './modules/points/points.service';
import type { AttendanceConfirmedEvent, ConfigChangedEvent, CourseCompletedEvent } from './shared/events';
import { releasedPlatform } from './modules/settings/app-version.rules';
import { RankRepository } from './modules/ranks/rank.repository';
import { rankRoutes } from './modules/ranks/rank.routes';
import { RankService } from './modules/ranks/rank.service';
import { appVersionRoutes, settingsRoutes } from './modules/settings/settings.routes';
import { SettingsService } from './modules/settings/settings.service';
import { StaffRepository } from './modules/staff/staff.repository';
import { staffRoutes } from './modules/staff/staff.routes';
import { StaffService } from './modules/staff/staff.service';
import { LocalDiskStorage } from './modules/uploads/storage.service';
import type { StorageService } from './modules/uploads/storage.service';
import { uploadRoutes } from './modules/uploads/upload.routes';
import { DomainEvents, eventBus } from './common/events/event-bus';
import { BranchRepository } from './modules/branches/branch.repository';
import { branchRoutes } from './modules/branches/branch.routes';
import { BranchService } from './modules/branches/branch.service';
import { ClassRepository } from './modules/classes/class.repository';
import { classRoutes } from './modules/classes/class.routes';
import { ClassService } from './modules/classes/class.service';
import { MembershipLifecycleRepository } from './modules/memberships/membership-lifecycle.repository';
import { MembershipLifecycleService } from './modules/memberships/membership-lifecycle.service';
import { MembershipRepository } from './modules/memberships/membership.repository';
import { membershipRoutes } from './modules/memberships/membership.routes';
import { MembershipService } from './modules/memberships/membership.service';
import { BatchRepository } from './modules/batch/batch.repository';
import { batchRoutes } from './modules/batch/batch.routes';
import { BatchService } from './modules/batch/batch.service';
import { jobs, registerJob } from './jobs/registry';
import { ScheduleRepository } from './modules/schedule/schedule.repository';
import { scheduleRoutes } from './modules/schedule/schedule.routes';
import { ScheduleService } from './modules/schedule/schedule.service';
import { CourseRepository } from './modules/courses/course.repository';
import { courseRoutes } from './modules/courses/course.routes';
import { CourseService } from './modules/courses/course.service';
import { CheckinRepository } from './modules/checkin/checkin.repository';
import { checkinRoutes } from './modules/checkin/checkin.routes';
import { CheckinCodeService } from './modules/checkin/checkin-code.service';
import { CheckinSessionService } from './modules/checkin/checkin-session.service';
import { CheckinService } from './modules/checkin/checkin.service';
import { LeaderboardSeasonService } from './modules/leaderboard/leaderboard-season.service';
import { LeaderboardRepository } from './modules/leaderboard/leaderboard.repository';
import { leaderboardRoutes } from './modules/leaderboard/leaderboard.routes';
import { LeaderboardService } from './modules/leaderboard/leaderboard.service';
import { StreakRepository } from './modules/streak/streak.repository';
import { streakRoutes } from './modules/streak/streak.routes';
import { StreakService } from './modules/streak/streak.service';
import { AttendanceQueryRepository } from './modules/attendance/attendance-query.repository';
import { AttendanceQueryService } from './modules/attendance/attendance-query.service';
import { AttendanceRepository } from './modules/attendance/attendance.repository';
import { attendanceRoutes } from './modules/attendance/attendance.routes';
import { AttendanceService } from './modules/attendance/attendance.service';
import { CourseProgressRepository } from './modules/courses/course-progress.repository';
import { CourseProgressService } from './modules/courses/course-progress.service';
import { ComebackRepository } from './modules/comeback/comeback.repository';
import { ComebackService } from './modules/comeback/comeback.service';
// [imports:feature-modules] (one line per module, keep alphabetical)

/** Everything the HTTP layer and the scheduled jobs need, wired once at startup. */
export interface Container {
  services: {
    audit: AuditService;
    settings: SettingsService;
    notifications: NotificationService;
    points: PointsService;
    ranks: RankService;
    members: MemberService;
    auth: AuthService;
    directory: UserDirectory;
    branches: BranchService;
    classes: ClassService;
    memberships: MembershipService;
    batch: BatchService;
    schedule: ScheduleService;
    staff: StaffService;
    armory: ArmoryService;
    redemptions: RedemptionService;
    challenges: ChallengeService;
    courses: CourseService;
    checkinCodes: CheckinCodeService;
    checkinSessions: CheckinSessionService;
    checkin: CheckinService;
    leaderboard: LeaderboardService;
    leaderboardSeasons: LeaderboardSeasonService;
    adminArmory: AdminArmoryService;
    inventory: InventoryService;
    streak: StreakService;
    home: HomeService;
    attendance: AttendanceService;
    dashboard: DashboardService;
    // [services:feature-modules] (declare as `name: Type;` and assign in the module block below)
  };
  storage: StorageService;
  /** Routers mounted under /api/v1 (every router declares its own full paths). */
  routers: Router[];
}

export interface ContainerOverrides {
  push?: PushProvider;
  otp?: OtpSender;
  storage?: StorageService;
}

/**
 * Composition root: the ONLY place where concrete classes are instantiated and
 * wired together (dependency inversion). Feature modules depend on the narrow
 * ports they need, never on each other's repositories.
 *
 * To add a module: create its repository/service/routes, instantiate them in
 * the matching section below and push its router into `routers`.
 */
export function buildContainer(overrides: ContainerOverrides = {}): Container {
  eventBus.clear();

  // ---- 1. platform ----
  const audit = new AuditService();
  const settings = new SettingsService(audit);
  const storage = overrides.storage ?? new LocalDiskStorage();
  const notifications = new NotificationService(
    new NotificationRepository(),
    overrides.push ?? createPushProvider(),
    audit,
  );

  // ---- 2. gamification core (ledger -> ranks) ----
  const points = new PointsService(new PointsRepository(), settings, audit);
  const ranks = new RankService(new RankRepository(), points, notifications, audit, settings);
  // Any DP change re-checks the rank (promotion, demotion, restoration) in the same transaction.
  eventBus.on<PointsAwardedEvent>(DomainEvents.POINTS_AWARDED, async (e) => {
    if (e.dpDelta !== 0) await ranks.reevaluate(e.memberId);
  });

  // Publishing a newer app build tells the phones of that platform.
  eventBus.on<ConfigChangedEvent>(DomainEvents.CONFIG_CHANGED, async (e) => {
    const platform = releasedPlatform(e);
    if (platform) await notifications.announceAppUpdate(platform);
  });

  // ---- 3. identity ----
  const members = new MemberService(new MemberRepository(), ranks, points, notifications, audit, settings);
  const auth = new AuthService(new AuthRepository(), members, overrides.otp ?? createOtpSender(), settings);
  const directory = new UserDirectory();
  const staff = new StaffService(new StaffRepository(), audit, settings);
  const armory = new ArmoryService(new ArmoryRepository());
  const redemptions = new RedemptionService(new RedemptionRepository(), audit, points, notifications);
  const challenges = new ChallengeService(new ChallengeRepository(), audit, points, settings, notifications);
  const home = new HomeService(new HomeRepository());
  const dashboard = new DashboardService(new DashboardRepository(), audit, notifications);
  const adminArmory = new AdminArmoryService(new AdminArmoryRepository(), audit);
  const inventory = new InventoryService(new InventoryRepository(), audit);
  const streak = new StreakService(new StreakRepository(), settings, points, audit, notifications);

  const services = {
    audit,
    settings,
    notifications,
    points,
    ranks,
    members,
    auth,
    directory,
    staff,
    armory,
    redemptions,
    challenges,
    adminArmory,
    inventory,
    streak,
    home,
    dashboard,
  } as Container['services'];

  registerJob({
    key: 'armory-redemption-expiry',
    name: 'Quá hạn nhận quà Armory',
    cron: '*/15 * * * *',
    run: async ({ now }) => {
      const result = await redemptions.expirePending(
        await settings.getNumber('armory.pending_pickup_expiry_days'),
        now,
      );
      return [`Hết hạn: ${result.expired}`, `Bỏ qua: ${result.skipped}`];
    },
  });
  registerJob({
    key: 'streak-weekly-close',
    name: 'Chốt chuỗi tập tuần',
    cron: '5 0 * * 1',
    run: ({ now }) => streak.closePreviousWeek(now),
  });
  registerJob({
    key: 'streak',
    name: 'Cảnh báo sắp mất chuỗi tập',
    cron: '0 9 * * 6',
    run: ({ now }) => streak.warnAtRiskMembers(now),
  });
  registerJob({
    key: 'challenge',
    name: 'Đóng thử thách hết hạn',
    cron: '*/15 * * * *',
    run: ({ now }) => challenges.closeExpired(now),
  });

  // ---- 4. feature modules ----
  // Each module registers itself here by adding ONE block: instantiate its repositories/services,
  // register event listeners, and push its router. Never reach into another module's repository;
  // depend on its exported port or listen to its domain events (src/shared/events.ts).
  const branches = new BranchService(new BranchRepository(), audit);
  services.branches = branches;
  const classes = new ClassService(new ClassRepository(), audit, settings, notifications);
  services.classes = classes;
  const memberships = new MembershipService(
    new MembershipRepository(),
    settings,
    notifications,
    audit,
    services.members,
    points,
  );
  services.memberships = memberships;
  const lifecycle = new MembershipLifecycleService(
    new MembershipLifecycleRepository(),
    new MembershipRepository(),
    notifications,
    audit,
    services.members,
    settings,
  );
  // Hourly: a used-up package closes as soon as the coach has graded its last session.
  registerJob({
    key: 'expiry',
    name: 'Đóng gói tập hết hạn',
    cron: '15 * * * *',
    run: ({ now }) => lifecycle.runExpiry(now),
  });
  registerJob({
    key: 'inactive',
    name: 'Chuyển tài khoản không hoạt động',
    cron: '30 0 * * *',
    run: ({ now }) => lifecycle.runInactivity(now),
  });
  registerJob({
    key: 'reminder',
    name: 'Nhắc gói tập sắp hết hạn',
    cron: '0 9 * * *',
    run: ({ now }) => lifecycle.runReminder(now),
  });
  registerJob({
    key: 'sessions',
    name: 'Sinh buổi tập từ lịch lớp',
    cron: '10 0 * * *',
    run: ({ now }) => classes.generateSessions(now),
  });
  const batch = new BatchService(new BatchRepository(), audit, jobs);
  services.batch = batch;
  const schedule = new ScheduleService(new ScheduleRepository());
  services.schedule = schedule;
  const courses = new CourseService(new CourseRepository(), audit);
  services.courses = courses;
  const checkinRepository = new CheckinRepository();
  const checkinCodes = new CheckinCodeService(checkinRepository, settings);
  services.checkinCodes = checkinCodes;
  const checkinSessions = new CheckinSessionService(checkinRepository, settings);
  services.checkinSessions = checkinSessions;
  const checkin = new CheckinService(checkinRepository, checkinCodes, checkinSessions, audit);
  services.checkin = checkin;
  const leaderboardRepository = new LeaderboardRepository();
  const leaderboard = new LeaderboardService(leaderboardRepository);
  services.leaderboard = leaderboard;
  const attendance = new AttendanceService(
    new AttendanceRepository(),
    memberships,
    points,
    settings,
    notifications,
    audit,
  );
  services.attendance = attendance;
  // A confirmed session advances the learner's challenges and course; a finished course may open a rank.
  const courseProgress = new CourseProgressService(new CourseProgressRepository(), audit);
  eventBus.on<AttendanceConfirmedEvent>(DomainEvents.ATTENDANCE_CONFIRMED, (e) =>
    challenges.recordConfirmedAttendance(e),
  );
  eventBus.on<AttendanceConfirmedEvent>(DomainEvents.ATTENDANCE_CONFIRMED, (e) =>
    courseProgress.recordConfirmedAttendance(e),
  );
  eventBus.on<CourseCompletedEvent>(DomainEvents.COURSE_COMPLETED, (e) => ranks.reevaluate(e.memberId));
  const leaderboardSeasons = new LeaderboardSeasonService(leaderboardRepository, audit, notifications);
  services.leaderboardSeasons = leaderboardSeasons;
  // Daily, so a server that was down on New Year still closes the season on its next run.
  registerJob({
    key: 'leaderboard-close',
    name: 'Chốt mùa bảng xếp hạng DP',
    cron: '20 0 * * *',
    run: ({ now, runBy }) => leaderboardSeasons.closeEndedSeasons(now, runBy),
  });
  // CMB: passing a session after a long absence earns the one-off comeback bonus.
  const comeback = new ComebackService(new ComebackRepository(), points, settings, notifications);
  eventBus.on<AttendanceConfirmedEvent>(DomainEvents.ATTENDANCE_CONFIRMED, (e) =>
    comeback.onAttendanceConfirmed(e),
  );
  // [modules:feature-modules]

  // ---- routers ----
  const routers: Router[] = [
    // Auth routes live under /auth, everything else declares absolute paths.
    Router().use('/auth', authRoutes(new AuthController(auth))),
    // Public: has to come before the routers that require a session for everything passing through them.
    appVersionRoutes(settings),
    memberRoutes(members),
    staffRoutes(staff),
    armoryRoutes(armory),
    redemptionRoutes(redemptions),
    challengeRoutes(challenges),
    homeRoutes(home),
    dashboardRoutes(dashboard),
    adminArmoryRoutes(adminArmory),
    inventoryRoutes(inventory),
    streakRoutes(streak),
    rankRoutes(ranks, directory),
    pointsRoutes(points),
    notificationRoutes(notifications),
    settingsRoutes(settings),
    auditRoutes(),
    uploadRoutes(storage),
    branchRoutes(branches),
    classRoutes(classes),
    membershipRoutes(memberships),
    batchRoutes(batch),
    scheduleRoutes(schedule),
    courseRoutes(courses),
    checkinRoutes(checkinCodes, checkinSessions, checkin),
    attendanceRoutes(attendance, new AttendanceQueryService(new AttendanceQueryRepository())),
    leaderboardRoutes(leaderboard, leaderboardSeasons),
    // [routers:feature-modules]
  ];

  return { services, storage, routers };
}
