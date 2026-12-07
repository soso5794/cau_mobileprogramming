import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../models/sport_icons.dart';

/// 사진 중심 디자인 부품 모음 (홈·세부 화면 공용).
///
/// 참고한 분위기: 큰 사진 배너 + 굵은 흰 글씨, 사진 위에 글씨를 얹은 종목 타일,
/// 왼쪽 사진 · 오른쪽 정보의 목록 카드, 어두운 무채색 안내 띠.
/// 다른 서비스의 이미지·로고는 쓰지 않고, 팀이 넣은 assets/sports 사진만 쓴다.
///
/// [10강 Themes] 색은 Theme.of(context).colorScheme에서 꺼내 쓰고,
/// 사진 위 글씨처럼 테마와 무관하게 항상 흰색이어야 하는 곳만 직접 지정한다.

/// Keep home tiles and recruitment photography separate from shared banners.
enum SportPhotoVariant { standard, homeTile, recruitment }

/// 종목 → 사진 파일. 사진이 없는 종목은 null (아이콘 + 색 배경으로 대신).
String? sportPhotoAsset(
  String sport, {
  SportPhotoVariant variant = SportPhotoVariant.standard,
}) {
  final name = switch (sport) {
    '농구' => 'basketball',
    '축구' => 'soccer',
    '런닝' || '러닝' => 'running',
    _ => null,
  };
  if (name == null) return null;
  final prefix = switch (variant) {
    SportPhotoVariant.standard => '',
    SportPhotoVariant.homeTile => 'home_',
    SportPhotoVariant.recruitment => 'recruitment_',
  };
  return 'assets/sports/$prefix$name.jpg';
}

/// 화면에 보여줄 종목 이름 ('런닝' → '러닝').
String sportDisplayName(String sport) => sport == '런닝' ? '러닝' : sport;

/// 안내 띠·사진 위 글씨에 쓰는 진한 검정.
const photoInk = Color(0xFF111111);

/// 종목 사진. 파일이 없거나 못 읽으면 종목 아이콘이 들어간 색 배경으로 대신한다.
class SportPhoto extends StatelessWidget {
  const SportPhoto({
    super.key,
    required this.sport,
    this.iconSize = 40,
    this.variant = SportPhotoVariant.standard,
  });
  final String sport;
  final double iconSize;
  final SportPhotoVariant variant;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget fallback() => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.tertiary],
        ),
      ),
      child: Center(
        child: Icon(sportIcon(sport), size: iconSize, color: Colors.white70),
      ),
    );
    final asset = sportPhotoAsset(sport, variant: variant);
    if (asset == null) return fallback();
    final alignment = switch ((variant, sport)) {
      (SportPhotoVariant.homeTile, '축구') => const Alignment(0, 0.65),
      (SportPhotoVariant.homeTile, '농구') => Alignment.topLeft,
      (SportPhotoVariant.recruitment, '농구') => const Alignment(0, 0.25),
      _ => Alignment.center,
    };
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      // 작은 원본 사진을 크게 늘릴 때 계단 현상을 줄인다
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => fallback(),
    );
  }
}

/// 사진 위 글씨가 잘 읽히도록 아래쪽을 어둡게 덮는 그라데이션.
class PhotoShade extends StatelessWidget {
  const PhotoShade({super.key, this.strength = 0.75});
  final double strength;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.black.withValues(alpha: strength * 0.25),
          Colors.black.withValues(alpha: strength),
        ],
      ),
    ),
  );
}

/// 홈 맨 위 큰 사진 배너. 높이는 글씨 양에 맞춰 늘어난다(큰 글씨에서도 넘치지 않게).
class PhotoHeroBanner extends StatelessWidget {
  const PhotoHeroBanner({
    super.key,
    required this.sport,
    required this.overline,
    required this.title,
    required this.subtitle,
    required this.actions,
  });
  final String sport, overline, title, subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        children: [
          Positioned.fill(child: SportPhoto(sport: sport, iconSize: 72)),
          const Positioned.fill(child: PhotoShade(strength: 0.8)),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 246),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    overline,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppText(
                    title,
                    style: const TextStyle(
                      color: white,
                      fontSize: 30,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppText(
                    subtitle,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 18),
                  Wrap(spacing: 10, runSpacing: 10, children: actions),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 사진 위에서 쓰는 알약 버튼. [filled]면 흰 바탕·검정 글씨, 아니면 흰 테두리.
class PhotoPillButton extends StatelessWidget {
  const PhotoPillButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = true,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final shape = const StadiumBorder();
    const padding = EdgeInsets.symmetric(horizontal: 18, vertical: 12);
    final text = AppText(
      label,
      style: const TextStyle(fontWeight: FontWeight.w600),
    );
    return filled
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: text,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: photoInk,
              minimumSize: const Size(0, 44),
              padding: padding,
              shape: shape,
            ),
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: text,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white70, width: 1.4),
              minimumSize: const Size(0, 44),
              padding: padding,
              shape: shape,
            ),
          );
  }
}

/// 사진 위에 종목 이름을 얹은 타일 (예: 농구 / 축구 / 러닝).
class SportPhotoTile extends StatelessWidget {
  const SportPhotoTile({
    super.key,
    required this.sport,
    required this.caption,
    required this.onTap,
    this.highlighted = false,
    this.aspectRatio = 0.82,
    this.variant = SportPhotoVariant.standard,
  });
  final String sport, caption;
  final VoidCallback onTap;
  final bool highlighted;
  final SportPhotoVariant variant;

  /// 가로 ÷ 세로. 폰에서는 세로로 긴 타일, 넓은 화면에서는 가로로 긴 타일.
  final double aspectRatio;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: context.tr('${sportDisplayName(sport)} · $caption'),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Material(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: highlighted ? scheme.primary : Colors.transparent,
              width: highlighted ? 2 : 0,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SportPhoto(sport: sport, variant: variant),
                const PhotoShade(strength: 0.7),
                if (highlighted)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: AppText(
                          '관심',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                // 좁은 화면·큰 글씨에서도 넘치지 않도록 글씨를 칸에 맞춰 줄인다
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 12,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          sportDisplayName(sport),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        AppText(
                          caption,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 왼쪽 사진 · 오른쪽 정보 목록 카드.
/// 작은 머리말(종목·상태) → 굵은 제목 → 아이콘 칩(날짜·인원) → 장소 순서.
class PhotoListCard extends StatelessWidget {
  const PhotoListCard({
    super.key,
    required this.sport,
    required this.overline,
    required this.title,
    required this.chips,
    required this.footer,
    required this.onTap,
    this.trailing,
    this.inkKey,
    this.variant = SportPhotoVariant.standard,
  });
  final String sport, overline, title, footer;
  final List<(IconData, String)> chips;
  final VoidCallback onTap;
  final String? trailing;
  final SportPhotoVariant variant;

  /// 테스트·접근성용으로 누르는 영역에 붙일 키
  final Key? inkKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: InkWell(
        key: inkKey,
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 108,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 118),
                  child: SportPhoto(
                    sport: sport,
                    iconSize: 32,
                    variant: variant,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppText(
                              overline.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 0.6,
                                fontWeight: FontWeight.w600,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                          if (trailing != null)
                            AppText(
                              trailing!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      AppText(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (icon, text) in chips)
                            _InfoChip(icon: icon, text: text),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.place_outlined, size: 14, color: muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: AppText(
                              footer,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outlineVariant.withAlpha(170)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Flexible(
              child: AppText(
                text,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 섹션 제목: 작은 머리말 + 굵은 제목 + (선택) 오른쪽 "전체 보기 →".
class PhotoSectionHeading extends StatelessWidget {
  const PhotoSectionHeading({
    super.key,
    required this.overline,
    required this.title,
    this.action,
    this.onAction,
  });
  final String overline, title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  overline,
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                AppText(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.45,
                  ),
                ),
              ],
            ),
          ),
          if (action != null && onAction != null)
            TextButton.icon(
              onPressed: onAction,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: AppText(action!),
            ),
        ],
      ),
    );
  }
}

/// 화면 아래 어두운 무채색 안내 띠 (예: "근처 코트 찾기").
class InkBand extends StatelessWidget {
  const InkBand({
    super.key,
    required this.overline,
    required this.title,
    required this.actions,
  });
  final String overline, title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [photoInk, Color(0xFF414141)],
      ),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            overline,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          AppText(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, children: actions),
        ],
      ),
    ),
  );
}

/// 그라데이션 카드 뒤에 깔 종목 사진 (어둡게 눌러서 흰 글씨가 잘 읽히게).
/// 사진이 없는 종목은 null → 기존 그라데이션만 보인다.
DecorationImage? sportBackdrop(String sport, {double darken = 0.55}) {
  final asset = sportPhotoAsset(sport);
  if (asset == null) return null;
  return DecorationImage(
    image: AssetImage(asset),
    fit: BoxFit.cover,
    filterQuality: FilterQuality.medium,
    colorFilter: ColorFilter.mode(
      Colors.black.withValues(alpha: darken),
      BlendMode.darken,
    ),
  );
}
