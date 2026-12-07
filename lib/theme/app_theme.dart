import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// 앱 전체 디자인을 한 곳에서 정의하는 파일. (10강: Themes)
///
/// 위젯마다 색과 글꼴을 직접 적으면, 나중에 색 하나를 바꿀 때 파일 전체를 뒤져야 한다.
/// 그래서 ThemeData에 한 번만 정의하고, 화면에서는 Theme.of(context)로 꺼내 쓴다.
class AppTheme {
  AppTheme._(); // 객체를 만들 필요 없는 "모음집" 클래스라 생성자를 막아둠

  /// 무채색 브랜드 팔레트 (라이트 모드 전용).
  static const Color selectionLime = Color(0xFFC7F53B);
  static const Color seed = Color(0xFF111111);
  static const Color gradientStart = Color(0xFF111111);
  static const Color gradientEnd = Color(0xFF4A4A4A);

  /// 글꼴: Pretendard를 줄인 AssistSans (assets/fonts/NOTICE.md 참고)
  static const String fontFamily = 'AssistSans';

  static ThemeData light() => _build();

  static ColorScheme _scheme() {
    // 기존 오류색과 주황색 기능 강조는 유지하고 브랜드 역할만 무채색화.
    final base = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2F6BFF),
      brightness: Brightness.light,
    );
    return base.copyWith(
      primary: seed,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFEDEDED),
      onPrimaryContainer: seed,
      primaryFixed: const Color(0xFFEDEDED),
      primaryFixedDim: const Color(0xFFD0D0D0),
      onPrimaryFixed: seed,
      onPrimaryFixedVariant: const Color(0xFF333333),
      secondary: const Color(0xFF525252),
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFEDEDED),
      onSecondaryContainer: seed,
      secondaryFixed: const Color(0xFFEDEDED),
      secondaryFixedDim: const Color(0xFFD0D0D0),
      onSecondaryFixed: seed,
      onSecondaryFixedVariant: const Color(0xFF333333),
      tertiary: const Color(0xFFF97316), // 기존 기능 포인트 주황
      tertiaryContainer: const Color(0xFFFFE8D6),
      onTertiaryContainer: const Color(0xFF7A2E00),
      surface: Colors.white,
      onSurface: seed,
      onSurfaceVariant: const Color(0xFF616161),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF5F5F5),
      surfaceContainer: const Color(0xFFEDEDED),
      surfaceContainerHigh: const Color(0xFFE5E5E5),
      surfaceContainerHighest: const Color(0xFFDEDEDE),
      surfaceDim: const Color(0xFFDADADA),
      surfaceBright: Colors.white,
      outline: const Color(0xFF858585),
      outlineVariant: const Color(0xFFD9D9D9),
      inverseSurface: const Color(0xFF303030),
      onInverseSurface: const Color(0xFFF5F5F5),
      inversePrimary: const Color(0xFFE0E0E0),
      surfaceTint: seed,
    );
  }

  /// 글자 스타일: 제목은 SemiBold, 보조 라벨은 Medium, 본문은 Regular.
  static TextTheme _text(ColorScheme scheme) {
    final base = Typography.material2021().black.apply(
      fontFamily: fontFamily,
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    TextStyle? heading(TextStyle? s, FontWeight w, [double spacing = -0.3]) =>
        s?.copyWith(fontWeight: w, letterSpacing: spacing, height: 1.25);
    return base.copyWith(
      displayLarge: heading(base.displayLarge, FontWeight.w600, -1),
      displayMedium: heading(base.displayMedium, FontWeight.w600, -1),
      displaySmall: heading(base.displaySmall, FontWeight.w600, -0.8),
      headlineLarge: heading(base.headlineLarge, FontWeight.w600, -0.6),
      headlineMedium: heading(base.headlineMedium, FontWeight.w600, -0.5),
      headlineSmall: heading(base.headlineSmall, FontWeight.w600, -0.4),
      titleLarge: heading(base.titleLarge, FontWeight.w600),
      titleMedium: heading(base.titleMedium, FontWeight.w600, -0.2),
      titleSmall: heading(base.titleSmall, FontWeight.w600, -0.1),
      bodyLarge: base.bodyLarge?.copyWith(height: 1.45, letterSpacing: -0.1),
      bodyMedium: base.bodyMedium?.copyWith(height: 1.4, letterSpacing: -0.1),
      bodySmall: base.bodySmall?.copyWith(
        height: 1.4,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w500),
      labelSmall: base.labelSmall?.copyWith(fontWeight: FontWeight.w500),
    );
  }

  static ThemeData _build() {
    final scheme = _scheme();
    final text = _text(scheme);

    // 둥근 모서리를 앱 전체에서 같은 값으로 맞춘다
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: scheme.outlineVariant.withAlpha(190)),
    );
    const background = Color(0xFFF5F5F5);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: text,
      // 중립적인 연회색 배경과 흰색 카드
      scaffoldBackgroundColor: background,

      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        toolbarHeight: 62.0,
        titleSpacing: 20,
        titleTextStyle: text.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.45,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 10,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: text.labelLarge?.copyWith(fontSize: 13),
        backgroundColor: Colors.white,
        selectedColor: selectionLime,
        checkmarkColor: seed,
        secondarySelectedColor: selectionLime,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          return states.contains(WidgetState.selected) ? selectionLime : null;
        }),
        checkColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) ? null : seed,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) &&
                    !states.contains(WidgetState.disabled)
                ? selectionLime
                : null,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) &&
                    !states.contains(WidgetState.disabled)
                ? seed
                : null,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: text.titleSmall,
        unselectedLabelStyle: text.titleSmall?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        labelColor: scheme.onSurface,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        dividerColor: scheme.outlineVariant,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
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
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        labelStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),

      // [10강] 컴포넌트 테마: 앱 안의 모든 FilledButton / OutlinedButton 모양을 한 번에 정한다
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: rounded,
          textStyle: text.titleSmall?.copyWith(fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: rounded,
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: text.titleSmall?.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 42),
          shape: rounded,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(42, 42),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          foregroundColor: scheme.onSurfaceVariant,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: scheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
      ),
      sliderTheme: const SliderThemeData(trackHeight: 5),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF222222),
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
    labelText: context.trOrNull(label),
    hintText: context.trOrNull(hint),
    prefixIcon: icon == null ? null : Icon(icon),
    suffixIcon: suffix,
    filled: true,
    fillColor: scheme.surfaceContainerHighest.withAlpha(110),
    border: border(Colors.transparent),
    enabledBorder: border(Colors.transparent),
    focusedBorder: border(scheme.primary, 2), // 선택된 칸만 검은 테두리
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
    this.padding = const EdgeInsets.all(18),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant.withAlpha(190)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(11),
            blurRadius: 18,
            offset: const Offset(0, 7),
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
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 19, color: scheme.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AppText(
            text,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
