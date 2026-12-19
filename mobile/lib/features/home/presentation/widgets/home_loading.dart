import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../core/design/hvp_context.dart';

/// Loading placeholders follow the Home layout without showing invented data.
class HomeLoading extends StatelessWidget {
  const HomeLoading({super.key});

  @override
  Widget build(BuildContext context) => _HomeShimmer(
        label: 'Đang tải trang chủ',
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
          children: const [
            Align(
                alignment: Alignment.centerLeft,
                child: _Block(width: 190, height: 28)),
            SizedBox(height: 16),
            _MembershipPlaceholder(),
            SizedBox(height: 12),
            _Block(height: 120, radius: 20),
            SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Block(height: 88, radius: 20)),
              SizedBox(width: 10),
              Expanded(child: _Block(height: 88, radius: 20)),
            ]),
            SizedBox(height: 24),
            Align(
                alignment: Alignment.centerLeft,
                child: _Block(width: 180, height: 20)),
            SizedBox(height: 12),
            _Block(height: 90, radius: 20),
            SizedBox(height: 8),
            _Block(height: 90, radius: 20),
            SizedBox(height: 24),
            Align(
                alignment: Alignment.centerLeft,
                child: _Block(width: 170, height: 20)),
            SizedBox(height: 12),
            _Block(height: 100, radius: 20),
          ],
        ),
      );
}

class HomeMembershipLoading extends StatelessWidget {
  const HomeMembershipLoading({super.key});

  @override
  Widget build(BuildContext context) => const _HomeShimmer(
        label: 'Đang tải gói tập',
        child: _MembershipPlaceholder(),
      );
}

class _HomeShimmer extends StatelessWidget {
  const _HomeShimmer({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        child: ExcludeSemantics(
          child: Shimmer.fromColors(
            baseColor: context.hvp.surfaceHigh,
            highlightColor: context.hvp.surfaceHighest,
            enabled: !MediaQuery.disableAnimationsOf(context),
            child: child,
          ),
        ),
      );
}

class _MembershipPlaceholder extends StatelessWidget {
  const _MembershipPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.hvp.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Block(width: 160, height: 22),
              SizedBox(height: 12),
              _Block(width: 130, height: 14),
              SizedBox(height: 16),
              _Block(height: 8),
              SizedBox(height: 14),
              _Block(height: 48, radius: 14),
            ]),
      );
}

class _Block extends StatelessWidget {
  const _Block({this.width, required this.height, this.radius = 6});
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        width: width ?? double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: context.hvp.surfaceHighest,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}
