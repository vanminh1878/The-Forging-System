import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/core/error/api_exception.dart';
import 'package:hvp_forging/core/widgets/hvp_button.dart';
import 'package:hvp_forging/features/class_admin/domain/class_models.dart';
import 'package:hvp_forging/features/class_admin/domain/class_rules.dart';
import 'package:hvp_forging/features/class_admin/presentation/screens/class_detail_screen.dart';
import 'package:hvp_forging/features/class_admin/presentation/widgets/enrol_member_sheet.dart';
import 'package:hvp_forging/features/reception_checkin/domain/member_hit.dart';
import 'package:hvp_forging/features/reception_checkin/presentation/reception_providers.dart';

import '../../helpers/scripted_adapter.dart';
import '../../helpers/test_harness.dart';
import 'support.dart';

MemberHit _hit(String id, String name, {String status = 'ACTIVE'}) => MemberHit(
    id: id,
    memberCode: 'HVP-$id',
    fullName: name,
    status: status,
    phone: '0901');

/// m1 is already in the class, m4 is no longer active.
class _FakeSearch implements MemberSearchRepository {
  @override
  Future<MemberSearchResult> search(String query) async =>
      MemberSearchResult(items: <MemberHit>[
        _hit('m1', 'Nguyễn Văn A'),
        _hit('m2', 'Trần Thị B'),
        _hit('m3', 'Lê Minh C'),
        _hit('m4', 'Phạm Quốc D', status: 'INACTIVE'),
      ], total: 4);
}

ClassSummary _summary({int? capacity = 20, bool isActive = true}) =>
    ClassSummary(
      id: 'c1',
      branchId: 'b1',
      name: 'Boxing sáng',
      sessionTypeCode: 'GROUP',
      weekdays: const <int>[1, 3, 5],
      startTime: '06:30',
      durationMinutes: 60,
      capacity: capacity,
      isActive: isActive,
      enrolledCount: 12,
    );

void main() {
  test('seats left: unlimited, free, full and over-full classes', () {
    expect(seatsLeft(12, null), isNull);
    expect(seatsLeft(12, 13), 1);
    expect(seatsLeft(12, 12), 0);
    expect(seatsLeft(12, 10), 0);
  });

  test('repository: batch enrolment path, body and the mapped result',
      () async {
    final t = buildRepo((o) => okEnvelope(<String, dynamic>{
          'added': <dynamic>[
            <String, dynamic>{'memberId': 'm2', 'enrollmentId': 'e2'}
          ],
          'failed': <dynamic>[
            <String, dynamic>{
              'memberId': 'm3',
              'code': 'ALREADY_ENROLLED',
              'message': 'Học viên đã có trong lớp này'
            }
          ],
        }));

    final result = await t.repo.enrolMany('c1', <String>['m2', 'm3']);

    expect(t.adapter.requests.single.method, 'POST');
    expect(
        t.adapter.requests.single.path, '/admin/classes/c1/enrollments/bulk');
    expect(t.adapter.requests.single.data, <String, dynamic>{
      'memberIds': <String>['m2', 'm3']
    });
    expect(result.addedIds, <String>['m2']);
    expect(result.failed.single.memberId, 'm3');
    expect(result.failed.single.code, 'ALREADY_ENROLLED');
    expect(result.failed.single.message, 'Học viên đã có trong lớp này');
  });

  test('repository: detail roster and remove path', () async {
    final t = buildRepo((o) => o.method == 'GET'
        ? okEnvelope(<String, dynamic>{
            ...classJson,
            'roster': <dynamic>[
              <String, dynamic>{
                'enrollmentId': 'e1',
                'memberId': 'm1',
                'memberCode': 'HVP-1',
                'fullName': 'A'
              }
            ]
          })
        : okEnvelope(<String, dynamic>{'ended': true}));
    final d = await t.repo.detail('c1');
    expect(d.roster.single.memberId, 'm1');
    await t.repo.removeMember('c1', 'm1');
    expect(t.adapter.requests[1].method, 'DELETE');
    expect(t.adapter.requests[1].path, '/admin/classes/c1/enrollments/m1');
  });

  Future<FakeClassRepository> show(WidgetTester tester,
      [FakeClassRepository? repo]) async {
    final fake = repo ?? FakeClassRepository();
    await pumpHvp(tester, const ClassDetailScreen(classId: 'c1'), overrides: [
      ...classOverrides(fake),
      memberSearchRepositoryProvider.overrideWithValue(_FakeSearch()),
    ]);
    await tester.pumpAndSettle();
    return fake;
  }

  Future<void> openRoster(WidgetTester tester) async {
    await tester.tap(find.text('HỌC VIÊN'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the roster', (tester) async {
    await show(tester);
    await openRoster(tester);
    expect(find.text('Nguyễn Văn A'), findsOneWidget);
  });

  testWidgets('empty roster message', (tester) async {
    await show(tester, FakeClassRepository()..roster = []);
    await openRoster(tester);
    expect(find.text('Lớp chưa có học viên.'), findsOneWidget);
  });

  testWidgets('exam button: active class opens the sheet, no "+" in the labels',
      (tester) async {
    await show(tester);
    expect(find.textContaining('+'), findsNothing);
    final exam = find.widgetWithText(HvpButton, 'TẠO BUỔI KIỂM TRA');
    expect(tester.widget<HvpButton>(exam).onPressed, isNotNull);
    expect(find.textContaining('không tạo được buổi kiểm tra'), findsNothing);
    await tester.tap(exam);
    await tester.pumpAndSettle();
    expect(find.text('Tên buổi kiểm tra *'), findsNothing); // optional field
    expect(find.text('Tên buổi kiểm tra'), findsOneWidget);
  });

  testWidgets('exam button: an inactive class disables it and says why',
      (tester) async {
    final repo = FakeClassRepository()
      ..detailSummary = const ClassSummary(
        id: 'c1',
        branchId: 'b1',
        name: 'Boxing sáng',
        sessionTypeCode: 'GROUP',
        weekdays: <int>[1, 3, 5],
        startTime: '06:30',
        durationMinutes: 60,
        isActive: false,
        enrolledCount: 12,
      );
    await show(tester, repo);
    final exam = find.widgetWithText(HvpButton, 'TẠO BUỔI KIỂM TRA');
    expect(tester.widget<HvpButton>(exam).onPressed, isNull);
    expect(find.text('Lớp đã ngừng hoạt động, không tạo được buổi kiểm tra.'),
        findsOneWidget);
    await tester.tap(exam, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Tên buổi kiểm tra'), findsNothing);
  });

  Future<void> openEnrol(WidgetTester tester) async {
    await openRoster(tester);
    await tester.tap(find.widgetWithText(HvpButton, 'THÊM HỌC VIÊN VÀO LỚP'));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String name) async {
    // The roster behind the sheet shows names too: tap the one in the sheet.
    await tester.tap(find.descendant(
        of: find.byType(EnrolMemberSheet), matching: find.text(name)));
    await tester.pump();
  }

  Finder button(String label) => find.widgetWithText(HvpButton, label);

  testWidgets('enrol: search, tick two, add them together, toast',
      (tester) async {
    final repo = await show(tester);
    await openEnrol(tester);
    expect(find.text('Trần Thị B'), findsOneWidget); // listed before typing
    expect(tester.widget<HvpButton>(button('CHỌN HỌC VIÊN')).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'Trần');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await pick(tester, 'Trần Thị B');
    await pick(tester, 'Lê Minh C');
    expect(find.text('Còn 8 chỗ · đã chọn 2'), findsOneWidget);
    await tester.tap(button('THÊM 2 HỌC VIÊN'));
    await tester.pumpAndSettle();

    expect(repo.enrolled, <String>['m2', 'm3']);
    expect(find.text('Đã thêm 2 học viên vào lớp.'), findsOneWidget);
    expect(find.byType(EnrolMemberSheet), findsNothing);
  });

  testWidgets('enrol: members in the class or inactive cannot be ticked',
      (tester) async {
    await show(tester);
    await openEnrol(tester);

    await pick(tester, 'Nguyễn Văn A');
    await pick(tester, 'Phạm Quốc D');

    expect(find.text('Đã trong lớp'), findsOneWidget);
    expect(find.text('Ngừng hoạt động'), findsOneWidget);
    expect(button('CHỌN HỌC VIÊN'), findsOneWidget);
  });

  testWidgets('enrol: select all stops at the free seats', (tester) async {
    await show(
        tester, FakeClassRepository()..detailSummary = _summary(capacity: 13));
    await openEnrol(tester);

    await tester.tap(find.text('Chọn tất cả'));
    await tester.pump();
    await pick(tester, 'Lê Minh C'); // no seat left for a second one

    expect(find.text('Đã chọn đủ số chỗ còn lại (1)'), findsOneWidget);
    expect(button('THÊM 1 HỌC VIÊN'), findsOneWidget);

    await tester.tap(find.text('Bỏ chọn tất cả'));
    await tester.pump();
    expect(button('CHỌN HỌC VIÊN'), findsOneWidget);
  });

  testWidgets('enrol: a full class says so and offers nothing', (tester) async {
    await show(
        tester, FakeClassRepository()..detailSummary = _summary(capacity: 12));
    await openEnrol(tester);

    await pick(tester, 'Trần Thị B');

    expect(find.text('Lớp đã đủ sĩ số'), findsOneWidget);
    expect(button('CHỌN HỌC VIÊN'), findsOneWidget);
  });

  testWidgets('enrol: a class without a limit takes everyone selectable',
      (tester) async {
    await show(tester,
        FakeClassRepository()..detailSummary = _summary(capacity: null));
    await openEnrol(tester);

    await tester.tap(find.text('Chọn tất cả'));
    await tester.pump();

    expect(find.text('Không giới hạn sĩ số · đã chọn 2'), findsOneWidget);
  });

  testWidgets('enrol: when someone cannot be added the result says who and why',
      (tester) async {
    final repo = FakeClassRepository()
      ..enrolResult = const BulkEnrolResult(
        addedIds: <String>['m2'],
        failed: <EnrolFailure>[
          EnrolFailure(
              memberId: 'm3',
              code: 'MEMBER_INACTIVE',
              message: 'Tài khoản học viên không còn hoạt động')
        ],
      );
    await show(tester, repo);
    await openEnrol(tester);
    await tester.tap(find.text('Chọn tất cả'));
    await tester.pump();
    await tester.tap(button('THÊM 2 HỌC VIÊN'));
    await tester.pumpAndSettle();

    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('THÊM 1 HỌC VIÊN THÀNH CÔNG'), findsOneWidget);
    expect(find.text('Boxing sáng · còn 1 người cần xử lý'), findsOneWidget);
    expect(find.text('13/20 (+1)'), findsOneWidget);
    expect(find.text('Tài khoản học viên không còn hoạt động'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Thêm học viên khác'), 120,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Thêm học viên khác'));
    await tester.pumpAndSettle();
    expect(button('CHỌN HỌC VIÊN'), findsOneWidget);
  });

  testWidgets('enrol error (not enough seats) is shown and the picks stay',
      (tester) async {
    final repo = FakeClassRepository()
      ..enrolError = const ApiException(
          code: 'CLASS_FULL', message: 'Lớp chỉ còn 1 chỗ', statusCode: 409);
    await show(tester, repo);
    await openEnrol(tester);
    await pick(tester, 'Trần Thị B');
    await tester.tap(button('THÊM 1 HỌC VIÊN'));
    await tester.pumpAndSettle();

    expect(find.text('Lớp chỉ còn 1 chỗ'), findsOneWidget);
    expect(button('THÊM 1 HỌC VIÊN'), findsOneWidget);
  });

  testWidgets('enrol: an inactive class disables the button and says why',
      (tester) async {
    await show(tester,
        FakeClassRepository()..detailSummary = _summary(isActive: false));
    await openRoster(tester);

    expect(tester.widget<HvpButton>(button('THÊM HỌC VIÊN VÀO LỚP')).onPressed,
        isNull);
    expect(find.text('Lớp đã ngừng hoạt động, không thêm được học viên.'),
        findsOneWidget);
  });

  testWidgets('reception may add learners but not remove them', (tester) async {
    await pumpHvp(tester,
        const ClassDetailScreen(classId: 'c1', readOnly: true, canEnrol: true),
        overrides: [
          ...classOverrides(FakeClassRepository()),
          memberSearchRepositoryProvider.overrideWithValue(_FakeSearch()),
        ]);
    await tester.pumpAndSettle();
    await openRoster(tester);

    expect(button('THÊM HỌC VIÊN VÀO LỚP'), findsOneWidget);
    expect(find.byTooltip('Cho rời lớp'), findsNothing);
  });

  testWidgets('remove asks for confirmation then calls the API',
      (tester) async {
    final repo = await show(tester);
    await openRoster(tester);
    await tester.tap(find.byTooltip('Cho rời lớp'));
    await tester.pumpAndSettle();
    expect(repo.removed, isEmpty);
    await tester.tap(find.widgetWithText(HvpButton, 'CHO RỜI LỚP'));
    await tester.pumpAndSettle();
    expect(repo.removed, <String>['m1']);
  });

  testWidgets('load error shows the API message', (tester) async {
    final repo = _Failing();
    await show(tester, repo);
    expect(find.textContaining('Lớp học not found'), findsOneWidget);
  });
}

class _Failing extends FakeClassRepository {
  @override
  Future<ClassDetail> detail(String id) async => throw const ApiException(
      code: 'NOT_FOUND', message: 'Lớp học not found', statusCode: 404);
}
