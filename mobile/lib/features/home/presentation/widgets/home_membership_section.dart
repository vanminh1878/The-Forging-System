import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/route_paths.dart';
import '../../../../core/design/hvp_context.dart';
import '../../../../core/design/hvp_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../membership/domain/membership_models.dart';
import '../../../membership/domain/membership_rules.dart';
import '../../../membership/presentation/providers/membership_providers.dart';
import 'home_card.dart';
import 'home_loading.dart';

class HomeMembershipSection extends ConsumerWidget {
  const HomeMembershipSection({super.key, required this.value});
  final AsyncValue<MyMembership> value;

  @override
  Widget build(BuildContext context, WidgetRef ref) => value.when(
        loading: () => const HomeMembershipLoading(),
        error: (_, __) => HomeCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Không tải được thông tin gói tập', style: context.txt.body),
            TextButton(
              onPressed: () => ref.invalidate(myMembershipProvider),
              child: const Text('Thử lại'),
            ),
          ]),
        ),
        data: (membership) {
          final package = membership.current;
          final fraction = package == null ? null : sessionsFraction(package);
          final banner = membershipBanner(membership);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (banner != null) ...[
                  HomeCard(
                    onTap: () => context.push(StudentPaths.membership),
                    child: Text(banner.title, style: context.txt.body),
                  ),
                  const SizedBox(height: 10),
                ],
                HomeCard(
                  highlighted: true,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => context.push(StudentPaths.membership),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(
                                      child: Text(
                                          package?.name ?? 'Chưa có gói tập',
                                          style: context.txt.titleM)),
                                  const SizedBox(width: 8),
                                  Flexible(
                                      child: _MembershipStatus(
                                          membership: membership)),
                                ]),
                                const SizedBox(height: 8),
                                if (package != null) ...[
                                  Text(
                                      package.endDate == null
                                          ? 'Không thời hạn'
                                          : 'Hết hạn ${formatCalendarDate(package.endDate!)}',
                                      style: context.txt.bodySmall),
                                  const SizedBox(height: 12),
                                  if (package.totalSessions == null)
                                    Text(
                                        'Đã tập ${package.usedSessions} buổi · Không giới hạn',
                                        style: context.txt.bodySmall)
                                  else
                                    Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                            'Đã tập ${package.usedSessions}/${package.totalSessions} buổi',
                                            style: context.txt.bodySmall),
                                        Text(
                                            '${package.sessionsRemaining ?? (package.totalSessions! - package.usedSessions).clamp(0, package.totalSessions!)} buổi còn lại',
                                            style: context.txt.bodySmall),
                                      ],
                                    ),
                                  if (fraction != null) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                            value: fraction,
                                            minHeight: 8,
                                            color: context.hvp.goldBright,
                                            backgroundColor:
                                                context.hvp.border)),
                                  ],
                                ] else
                                  Text('Xem thông tin gói tập',
                                      style: context.txt.bodySmall),
                                if (membership.scheduled != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                      'Gói tiếp theo: ${membership.scheduled!.name}',
                                      style: context.txt.bodySmall),
                                ],
                              ]),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: context.hvp.gold,
                              foregroundColor: context.hvp.onGold,
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => context.go(StudentPaths.checkin),
                            icon: const Icon(HvpIcons.scan, size: 18),
                            label: Text('QR CHECK-IN',
                                style: context.txt.titleS.copyWith(
                                    color: context.hvp.onGold,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ]),
                ),
              ]);
        },
      );
}

class _MembershipStatus extends StatelessWidget {
  const _MembershipStatus({required this.membership});
  final MyMembership membership;

  @override
  Widget build(BuildContext context) {
    final colors = context.hvp;
    final active = membership.memberStatus == MemberStatus.active;
    final label = membership.current == null && active
        ? 'Chưa có gói'
        : membership.memberStatus.label;
    final color = active && membership.current != null
        ? colors.emerald
        : colors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: active && membership.current != null
              ? colors.emeraldSoft
              : colors.surfaceHigh,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: color)),
      child: Text(label,
          textAlign: TextAlign.center,
          style: context.txt.caption
              .copyWith(color: color, fontWeight: FontWeight.w700)),
    );
  }
}
