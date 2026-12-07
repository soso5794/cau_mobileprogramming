import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 내정보에서 여는 기존 기능(주간 계획·분석·AI)을 새 하단 메뉴 안에서 보여준다.
class FeaturePage extends StatelessWidget {
  const FeaturePage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: context.tr('뒤로'),
        icon: const Icon(Icons.chevron_left_rounded, size: 30),
        onPressed: () => context.canPop() ? context.pop() : context.go('/me'),
      ),
      title: AppText(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: SizedBox.expand(child: child),
      ),
    ),
  );
}
