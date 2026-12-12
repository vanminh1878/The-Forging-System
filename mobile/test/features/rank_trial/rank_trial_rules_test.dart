import 'package:flutter_test/flutter_test.dart';
import 'package:hvp_forging/features/rank_trial/domain/rank_trial.dart';

import 'fixtures.dart';

void main() {
  test('who may decide: coaches never get an admin rank', () {
    final coachTrial = trial();
    final headCoachTrial = trial(approverRole: RankTrialApprover.headCoach);

    expect(RankTrialAudience.coach.canDecide(coachTrial), isTrue);
    expect(RankTrialAudience.coach.canDecide(headCoachTrial), isTrue);
    expect(RankTrialAudience.coach.canDecide(adminTrial), isFalse);
    expect(RankTrialAudience.admin.canDecide(coachTrial), isTrue);
    expect(RankTrialAudience.admin.canDecide(adminTrial), isTrue);
  });

  test('only pending and scheduled requests can be decided', () {
    for (final status in RankTrialStatus.values) {
      final open = status == RankTrialStatus.pending ||
          status == RankTrialStatus.scheduled;
      expect(RankTrialAudience.admin.canDecide(trial(status: status)), open,
          reason: status.name);
    }
  });

  test('unknown wire values fall back to the safest choice', () {
    expect(RankTrialStatus.parse('SOMETHING'), RankTrialStatus.unknown);
    expect(RankTrialStatus.parse(null), RankTrialStatus.unknown);
    expect(RankTrialApprover.parse('SOMETHING'), RankTrialApprover.admin);
    expect(RankTrialApprover.parse('HEAD_COACH'), RankTrialApprover.headCoach);
  });

  test('the note is trimmed and blank means none', () {
    expect(normalizeRankTrialNote(null), isNull);
    expect(normalizeRankTrialNote(''), isNull);
    expect(normalizeRankTrialNote('  \n\t '), isNull);
    expect(normalizeRankTrialNote('  Tốt <3 🥊 '), 'Tốt <3 🥊');
  });

  test('note length is checked as the API counts it', () {
    expect(validateRankTrialNote(''), isNull);
    expect(validateRankTrialNote('a' * 499), isNull);
    expect(validateRankTrialNote('a' * 500), isNull);
    expect(validateRankTrialNote('a' * 501), isNotNull);
    expect(validateRankTrialNote('  ${'a' * 500}  '), isNull,
        reason: 'surrounding spaces are not sent');
    // An emoji is two UTF-16 units; a decomposed Vietnamese vowel is several.
    expect(validateRankTrialNote('🥊' * 250), isNull);
    expect(validateRankTrialNote('🥊' * 251), isNotNull);
    expect(validateRankTrialNote('ế' * 167), isNotNull);
  });

  test('waiting days follow the Vietnamese calendar', () {
    // 23:30 on 1 March in Vietnam.
    final sent = DateTime.utc(2026, 3, 1, 16, 30);

    expect(rankTrialWaitingDays(sent, DateTime.utc(2026, 3, 1, 16, 59)), 0);
    expect(rankTrialWaitingDays(sent, DateTime.utc(2026, 3, 1, 17)), 1,
        reason: 'midnight in Vietnam');
    expect(rankTrialWaitingDays(sent, DateTime.utc(2026, 3, 13, 2)), 12);
    expect(rankTrialWaitingDays(sent, DateTime.utc(2026, 2, 1)), 0,
        reason: 'a phone clock behind the server never shows negative days');
  });
}
