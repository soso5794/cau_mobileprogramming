import 'package:flutter/material.dart';

/// 앱 전체 디자인을 한 곳에서 정의하는 파일. (10강: Themes)
///
/// 위젯마다 색과 글꼴을 직접 적으면, 나중에 색 하나를 바꿀 때 파일 전체를 뒤져야 한다.
/// 그래서 ThemeData에 한 번만 정의하고, 화면에서는 Theme.of(context)로 꺼내 쓴다.
class AppTheme {
  AppTheme._(); // 객체를 만들 필요 없는 "모음집" 클래스라 생성자를 막아둠

  /// 브랜드 색. 스포티한 파랑 (참고 시안의 파란 버튼·강조색 느낌).
  /// [10강] ColorScheme.fromSeed: 색 하나만 주면 전체 팔레트를 자동으로 만든다.
  /// 자동 팔레트는 채도가 낮아져서, 버튼·강조색(primary)만 선명한 값으로 다시 지정한다.
  static const Color seed = Color(0xFF2F6BFF);

  /// 로그인 배경·AI 화면 등에 쓰는 파랑 그라데이션
  static const Color gradientStart = Color(0xFF2F6BFF);
  static const Color gradientEnd = Color(0xFF5FA2FF);

  /// 글꼴: Pretendard를 줄인 AssistSans (assets/fonts/NOTICE.md 참고)
  static const String fontFamily = 'AssistSans';

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  /// 가독성 기준으로 직접 고른 바탕·글자 색.
  /// 본문 글자는 바탕과 대비가 충분한 진한 색, 보조 글자도 너무 연하지 않게 했다.
  static ColorScheme _scheme(Brightness brightness) {
    final base = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    if (brightness == Brightness.light) {
      return base.copyWith(
        primary: const Color(0xFF2F6BFF),
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFDCE6FF),
        onPrimaryContainer: const Color(0xFF0B2A6B),
        secondaryContainer: const Color(0xFFE3EBFF),
        onSecondaryContainer: const Color(0xFF0B2A6B),
        tertiary: const Color(0xFFF97316), // 포인트 주황 (메달·강조)
        tertiaryContainer: const Color(0xFFFFE8D6),
        onTertiaryContainer: const Color(0xFF7A2E00),
        surface: Colors.white,
        onSurface: const Color(0xFF0F172A), // 본문: 거의 검정
        onSurfaceVariant: const Color(0xFF475569), // 보조 글자: 진한 회색
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: const Color(0xFFF8FAFC),
        surfaceContainer: const Color(0xFFF1F4F9),
        surfaceContainerHigh: const Color(0xFFE9EEF5),
        surfaceContainerHighest: const Color(0xFFE2E8F0),
        outline: const Color(0xFF94A3B8),
        outlineVariant: const Color(0xFFDDE3EC),
      );
    }
    return base.copyWith(
      primary: const Color(0xFF5B8CFF),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFF1E3A7A),
      onPrimaryContainer: const Color(0xFFDCE6FF),
      secondaryContainer: const Color(0xFF233A6E),
      onSecondaryContainer: const Color(0xFFDCE6FF),
      tertiary: const Color(0xFFFB923C),
      tertiaryContainer: const Color(0xFF4A2410),
      onTertiaryContainer: const Color(0xFFFFE8D6),
      surface: const Color(0xFF11161F),
      onSurface: const Color(0xFFF1F5F9),
      onSurfaceVariant: const Color(0xFFB4C0D3),
      surfaceContainerLowest: const Color(0xFF0A0E14),
      surfaceContainerLow: const Color(0xFF151B25),
      surfaceContainer: const Color(0xFF1A2130),
      surfaceContainerHigh: const Color(0xFF202838),
      surfaceContainerHighest: const Color(0xFF283142),
      outline: const Color(0xFF64748B),
      outlineVariant: const Color(0xFF2E3748),
    );
  }

  /// 글자 스타일: 제목은 굵고 촘촘하게, 본문은 줄 간격을 넉넉하게.
  static TextTheme _text(ColorScheme scheme) {
    final base =
        (scheme.brightness == Brightness.dark
                ? Typography.material2021().white
                : Typography.material2021().black)
            .apply(
              fontFamily: fontFamily,
              bodyColor: scheme.onSurface,
              displayColor: scheme.onSurface,
            );
    TextStyle? heavy(TextStyle? s, FontWeight w, [double spacing = -0.3]) =>
        s?.copyWith(fontWeight: w, letterSpacing: spacing, height: 1.25);
    return base.copyWith(
      displayLarge: heavy(base.displayLarge, FontWeight.w900, -1),
      displayMedium: heavy(base.displayMedium, FontWeight.w900, -1),
      displaySmall: heavy(base.displaySmall, FontWeight.w800, -0.8),
      headlineLarge: heavy(base.headlineLarge, FontWeight.w800, -0.6),
      headlineMedium: heavy(base.headlineMedium, FontWeight.w800, -0.5),
      headlineSmall: heavy(base.headlineSmall, FontWeight.w800, -0.4),
      titleLarge: heavy(base.titleLarge, FontWeight.w800),
      titleMedium: heavy(base.titleMedium, FontWeight.w700, -0.2),
      titleSmall: heavy(base.titleSmall, FontWeight.w700, -0.1),
      bodyLarge: base.bodyLarge?.copyWith(height: 1.45, letterSpacing: -0.1),
      bodyMedium: base.bodyMedium?.copyWith(height: 1.4, letterSpacing: -0.1),
      bodySmall: base.bodySmall?.copyWith(
        height: 1.4,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: base.labelSmall?.copyWith(fontWeight: FontWeight.w600),
    );
  }

  static ThemeData _build(Brightness brightness) {
    final scheme = _scheme(brightness);
    final text = _text(scheme);
    final isDark = brightness == Brightness.dark;

    // 둥근 모서리를 앱 전체에서 같은 값으로 맞춘다
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: scheme.outlineVariant),
    );
    final background = isDark
        ? const Color(0xFF0A0E14)
        : const Color(0xFFF3F5F9);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      // 배경은 아주 연한 회청색(다크: 거의 검정) → 흰 카드가 떠 보인다
      scaffoldBackgroundColor: background,

      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 20),
      ),
      cardTheme: CardThemeData(
        color: isDark ? scheme.surfaceContainer : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: cardShape,
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: text.titleSmall?.copyWith(
          fontSize: 15,
          color: scheme.onSurface,
        ),
        subtitleTextStyle: text.bodySmall?.copyWith(fontSize: 13),
        iconColor: scheme.primary,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: text.labelLarge?.copyWith(fontSize: 13),
        backgroundColor: isDark ? scheme.surfaceContainerHigh : Colors.white,
        selectedColor: scheme.secondaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? scheme.surface : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: text.titleSmall,
        unselectedLabelStyle: text.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        labelColor: scheme.onSurface,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        dividerColor: scheme.outlineVariant,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? scheme.surfaceContainerHigh
            : scheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),

      // [10강] 컴포넌트 테마: 앱 안의 모든 FilledButton / OutlinedButton 모양을 한 번에 정한다
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: rounded,
          textStyle: text.titleSmall?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: rounded,
          side: BorderSide(color: scheme.outline),
          textStyle: text.titleSmall?.copyWith(fontSize: 16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: text.labelLarge),
      ),
      sliderTheme: const SliderThemeData(trackHeight: 5),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// 운동 지수(0~100)에 따른 색. 여러 화면에서 같은 기준을 쓰려고 여기 모았다.
class ScoreColors {
  ScoreColors._();

  static const Color good = Color(0xFF22C55E); // 70점 이상: 초록
  static const Color normal = Color(0xFFF59E0B); // 40~69점: 주황
  static const Color bad = Color(0xFFEF4444); // 40점 미만: 빨강

  static Color of(int score) {
    if (score >= 70) return good;
    if (score >= 40) return normal;
    return bad;
  }

  static String label(int score) {
    if (score >= 70) return '좋음';
    if (score >= 40) return '보통';
    return '나쁨';
  }
}

/// 입력칸 공통 꾸미기: 둥근 모서리 + 앞쪽 아이콘 + 연한 배경
InputDecoration appInputDecoration(
  BuildContext context, {
  String? label,
  String? hint,
  IconData? icon,
  Widget? suffix,
}) {
  final scheme = Theme.of(context).colorScheme;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: icon == null ? null : Icon(icon),
    suffixIcon: suffix,
    filled: true,
    fillColor: scheme.surfaceContainerHighest.withAlpha(110),
    border: border(Colors.transparent),
    enabledBorder: border(Colors.transparent),
    focusedBorder: border(scheme.primary, 2), // 선택된 칸만 파란 테두리
    errorBorder: border(scheme.error),
    focusedErrorBorder: border(scheme.error, 2),
  );
}

/// 흰색 둥근 카드 + 부드러운 그림자. Card 대신 직접 만든 재사용 위젯.
class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (isDark ? scheme.surfaceContainer : Colors.white),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: isDark
            ? null // 다크모드에선 그림자가 잘 안 보여서 생략
            : [
                BoxShadow(
                  color: Colors.black.withAlpha(15),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// 카드 위의 작은 제목 (아이콘 + 글자)
class SectionTitle extends StatelessWidget {
  final IconData icon;
  final String text;

  const SectionTitle({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
