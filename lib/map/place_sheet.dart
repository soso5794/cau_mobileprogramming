import 'package:exercise_assist/l10n/app_localizations.dart';
import '../recruitment/recruitment_location.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../community/community_data.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import '../routing/app_routes.dart';
import '../weather/weather_forecast.dart';
import '../weather/weather_service.dart';
import 'recruitment_pins.dart';
import 'sport_place.dart';

/// 점수 → 등급 라벨/색. 지도 마커 카드와 시트에서 같이 쓴다.
({String label, Color color}) conditionGrade(int score) {
  if (score >= 70) return (label: '좋음', color: const Color(0xFF16824A));
  if (score >= 40) return (label: '보통', color: const Color(0xFFE0A100));
  return (label: '주의', color: const Color(0xFFD64545));
}

/// 마커를 누르면 아래에서 올라오는 장소 상세 시트.
///
/// [6강 async] FutureBuilder로 날씨 HTTP 요청(기존 WeatherService)을 기다리고,
/// 받은 시간별 예보에 기존 ExerciseConditions 규칙을 적용해 종목별 지수를 보여준다.
class PlaceSheet extends StatefulWidget {
  const PlaceSheet({
    super.key,
    required this.place,
    required this.service,
    this.sport,
    this.distanceKm,
  });

  final SportPlace place;
  final WeatherService service;
  final String? sport; // 지도에서 선택한 필터 종목 (없으면 장소의 모든 종목)
  final double? distanceKm;

  @override
  State<PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<PlaceSheet> {
  late Future<WeatherForecast> _forecast;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _forecast = context.read<AppState>().forecastForPlace(
        widget.place.toWeatherPlace(),
      );
      _initialized = true;
    }
  }

  void _retry() => setState(
    () => _forecast = context.read<AppState>().forecastForPlace(
      widget.place.toWeatherPlace(),
      refresh: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final scheme = Theme.of(context).colorScheme;
    final app = context.watch<AppState>();
    final sports = widget.sport == null ? place.sports : [widget.sport!];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText(
              place.name,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            AppText(
              [
                place.area,
                place.kind,
                if (widget.distanceKm != null)
                  '내 위치에서 ${formatDistance(widget.distanceKm!)}',
              ].join(' · '),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (place.note.isNotEmpty) ...[
              const SizedBox(height: 10),
              AppText(place.note, style: const TextStyle(fontSize: 13)),
            ],
            const SizedBox(height: 14),

            // ── 장소 정보 (사진·주소·운영시간·이용료·예약) ──
            _PlaceDetails(place: place),
            const SizedBox(height: 18),

            // ── 이 장소에서 열리는 모집글 ──
            _PostsHere(
              place: place,
              sport: widget.sport,
              posts: app.members.operations.posts,
            ),
            const SizedBox(height: 18),

            // ── 내 운동 장소로 저장 (종목별 토글) ──
            const AppText(
              '내 운동 장소로 저장',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final sport in sportsInDisplayOrder(place.sports))
                  FilterChip(
                    key: ValueKey('save-${place.id}-$sport'),
                    avatar: Icon(
                      sportIcon(sport),
                      size: 18,
                      color: app.locationsOf(sport).contains(place.name)
                          ? sportSelectionForeground(sportColor(sport))
                          : sportColor(sport),
                    ),
                    label: AppText(sport),
                    selected: app.locationsOf(sport).contains(place.name),
                    selectedColor: sportSelectionColor(sport),
                    labelStyle:
                        app.locationsOf(sport).contains(place.name) &&
                            sportSelectionColor(sport) != null
                        ? TextStyle(
                            color: sportSelectionForeground(
                              sportSelectionColor(sport)!,
                            ),
                          )
                        : null,
                    checkmarkColor: sportSelectionColor(sport) == null
                        ? null
                        : sportSelectionForeground(sportSelectionColor(sport)!),
                    onSelected: app.members.busy
                        ? null
                        : (on) async {
                            final ok = on
                                ? await app.addLocation(
                                    sport,
                                    place.name,
                                    at: _asLocation(place), // 좌표도 저장 → 지도에 ★
                                  )
                                : await app.removeLocation(sport, place.name);
                            if (!ok && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: AppText(
                                    app.members.error ?? '장소를 저장하지 못했어요.',
                                  ),
                                ),
                              );
                            }
                          },
                  ),
              ],
            ),
            const SizedBox(height: 18),

            // ── 실시간 날씨 + 종목별 운동 지수 ──
            FutureBuilder<WeatherForecast>(
              future: _forecast,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText('이 장소의 날씨를 불러오는 중…'),
                      SizedBox(height: 8),
                      LinearProgressIndicator(),
                    ],
                  );
                }
                if (snap.hasError || !snap.hasData) {
                  final error = snap.error;
                  return Row(
                    children: [
                      Expanded(
                        child: AppText(
                          error is WeatherFailure
                              ? error.message
                              : '날씨를 불러오지 못했어요.',
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
                      TextButton(
                        onPressed: _retry,
                        child: const AppText('다시 시도'),
                      ),
                    ],
                  );
                }
                return _WeatherSummary(
                  forecast: snap.data!,
                  sports: sports,
                  evaluationHour: app.weatherEvaluationHour,
                );
              },
            ),
            const SizedBox(height: 18),
            // 지도 → 모집글 작성: 장소·좌표를 미리 채운 작성 화면으로 이동
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('place-create-recruitment'),
                onPressed: () {
                  final sport = widget.sport ?? place.sports.first;
                  // 시트가 닫히면 이 context는 사라지므로 router를 먼저 잡아둔다.
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  router.push(
                    AppRoutes.recruitmentCreate(sport, at: _asLocation(place)),
                  );
                },
                icon: const Icon(Icons.edit_outlined),
                label: const AppText('이 장소로 모집하기'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.go(AppRoutes.match);
                },
                icon: const Icon(Icons.groups_outlined),
                label: const AppText('이 근처 매치 보러 가기'),
              ),
            ),
            const SizedBox(height: 6),
            AppText(
              '지수는 수업용 규칙 기반 점수예요. 코트 예약·점유 상태는 표시하지 않아요.',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherSummary extends StatelessWidget {
  const _WeatherSummary({
    required this.forecast,
    required this.sports,
    required this.evaluationHour,
  });
  final WeatherForecast forecast;
  final List<String> sports;
  final int evaluationHour;

  @override
  Widget build(BuildContext context) {
    final now = forecast.current;
    final next12 = forecast.hours
        .where((sample) => !sample.time.isBefore(forecast.current.time))
        .take(12)
        .toList();
    final todayKst = koreaNow();
    final scoreSample = weatherSampleAtKst(
      forecast,
      todayKst,
      hour: evaluationHour,
    );
    final scheme = Theme.of(context).colorScheme;

    Widget stat(IconData icon, String value, String label) => Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(height: 3),
          AppText(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          AppText(
            label,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          '현재 날씨 · ${koreanWeatherTime(now.time)} 기준',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            stat(
              Icons.thermostat,
              '${now.temperature.toStringAsFixed(1)}°C',
              '기온',
            ),
            stat(
              Icons.umbrella_outlined,
              '${now.precipitation.toStringAsFixed(1)}mm',
              '현재 강수',
            ),
            stat(Icons.air, '${now.wind.toStringAsFixed(1)}m/s', '바람'),
            stat(Icons.water_drop_outlined, '${now.humidity.round()}%', '습도'),
          ],
        ),
        const SizedBox(height: 5),
        AppText(
          '예보 조회 시각: ${koreanWeatherTime(forecast.fetchedAt)} KST',
          style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        for (final sport in sportsInDisplayOrder(sports)) ...[
          _SportScoreRow(sport: sport, now: scoreSample, hours: next12),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _SportScoreRow extends StatelessWidget {
  const _SportScoreRow({
    required this.sport,
    required this.now,
    required this.hours,
  });
  final String sport;
  final WeatherSample? now;
  final List<WeatherSample> hours;

  @override
  Widget build(BuildContext context) {
    final sample = now;
    if (sample == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: AppText(
          '$sport · 시간별 예보 조회 불가',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final score = ExerciseConditions.evaluate(sport, sample).score;
    final grade = conditionGrade(score);
    // 앞으로 12시간 중 지수가 가장 높은 시간 (동점이면 더 이른 시간)
    if (hours.isEmpty) {
      return AppText(
        '$sport · 향후 시간별 예보 조회 불가',
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    var best = hours.first;
    var bestScore = ExerciseConditions.evaluate(sport, best).score;
    for (final hour in hours.skip(1)) {
      final s = ExerciseConditions.evaluate(sport, hour).score;
      if (s > bestScore) {
        best = hour;
        bestScore = s;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(sportIcon(sport), color: sportColor(sport), size: 20),
            const SizedBox(width: 6),
            AppText(sport, style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            AppText(
              '$score점 · ${grade.label}',
              style: TextStyle(fontWeight: FontWeight.w600, color: grade.color),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: score / 100,
            minHeight: 8,
            color: grade.color,
            backgroundColor: grade.color.withAlpha(40),
          ),
        ),
        const SizedBox(height: 4),
        AppText(
          '운동 점수 기준: ${koreanWeatherTime(sample.time)} KST',
          style: const TextStyle(fontSize: 11),
        ),
        AppText(
          '12시간 내 추천: ${koreanWeatherTime(best.time)} ($bestScore점)',
          style: const TextStyle(fontSize: 12),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const AppText('점수 산정 근거', style: TextStyle(fontSize: 12)),
          children: [
            for (final reason in ExerciseConditions.evaluate(
              sport,
              sample,
            ).reasons)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: AppText(
                    '• $reason',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// 지도 장소 → 저장·모집용 위치 (이름·좌표·주소)
RecruitmentLocation _asLocation(SportPlace place) => RecruitmentLocation(
  name: place.name,
  latitude: place.latitude,
  longitude: place.longitude,
  // 공공데이터 장소는 도로명 주소, 직접 고른 장소는 "동작구"처럼 구 이름만 있다
  address: place.address.isNotEmpty
      ? place.address
      : place.area.contains(' ')
      ? place.area
      : '서울 ${place.area}',
);

/// 장소 상세 정보. 모르는 값은 '정보 없음'으로 보여주고, 출처를 함께 적는다.
class _PlaceDetails extends StatelessWidget {
  const _PlaceDetails({required this.place});
  final SportPlace place;

  static const _unknown = '정보 없음';

  Future<void> _open(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await launchUrl(uri)) return;
    } catch (_) {}
    messenger.showSnackBar(SnackBar(content: AppText('열 수 없어요: $uri')));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget row(
      IconData icon,
      String label,
      String value, {
      VoidCallback? onTap,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: value.isEmpty ? null : onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
            SizedBox(
              width: 64,
              child: AppText(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(
              child: AppText(
                value.isEmpty ? _unknown : value,
                style: TextStyle(
                  color: value.isEmpty
                      ? scheme.onSurfaceVariant
                      : onTap != null
                      ? scheme.primary
                      : null,
                  decoration: value.isNotEmpty && onTap != null
                      ? TextDecoration.underline
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      key: ValueKey('place-details-${place.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppText('장소 정보', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        // 사진: 공공데이터가 준 시설 사진만 쓴다 (없으면 '사진 없음', 실패하면 안내)
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 7,
            child: place.photoUrl.isEmpty
                ? const _PhotoPlaceholder(
                    icon: Icons.image_not_supported_outlined,
                    text: '등록된 사진 없음',
                  )
                : GestureDetector(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                        child: InteractiveViewer(
                          child: Image.network(
                            place.photoUrl,
                            errorBuilder: (_, _, _) => const _PhotoPlaceholder(
                              icon: Icons.broken_image_outlined,
                              text: '사진을 불러오지 못했어요',
                            ),
                          ),
                        ),
                      ),
                    ),
                    child: Image.network(
                      place.photoUrl,
                      key: const ValueKey('place-photo'),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const _PhotoPlaceholder(
                        icon: Icons.broken_image_outlined,
                        text: '사진을 불러오지 못했어요',
                      ),
                    ),
                  ),
          ),
        ),
        if (place.photoUrl.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: AppText(
              '시설 제공 사진 · 눌러서 크게 보기',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ),
        const SizedBox(height: 10),
        row(Icons.place_outlined, '주소', place.address),
        row(
          Icons.my_location_outlined,
          '위치',
          '${place.latitude.toStringAsFixed(5)}, ${place.longitude.toStringAsFixed(5)}',
        ),
        row(
          place.isIndoor ? Icons.roofing_outlined : Icons.park_outlined,
          '실내외',
          place.isIndoor
              ? '실내'
              : (place.isImported || place.kind.isNotEmpty ? '실외' : ''),
        ),
        row(Icons.schedule_outlined, '운영시간', place.hours),
        row(Icons.payments_outlined, '이용료', place.fee),
        row(Icons.event_available_outlined, '예약', place.booking),
        row(
          Icons.call_outlined,
          '전화',
          place.phone,
          onTap: () => _open(context, Uri(scheme: 'tel', path: place.phone)),
        ),
        row(
          Icons.link_outlined,
          '홈페이지',
          place.homepage,
          onTap: () => _open(context, Uri.parse(place.homepage)),
        ),
        const SizedBox(height: 2),
        AppText(
          '출처: ${place.sourceLabel}\n'
          '날씨가 좋아도 코트가 비어 있거나 예약 가능하다는 뜻은 아니에요.',
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: scheme.onSurfaceVariant),
            const SizedBox(height: 4),
            AppText(
              text,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// 이 장소에서 열리는 모집글: 날짜·시간 / 제목 / 인원 → 누르면 모집 상세.
class _PostsHere extends StatelessWidget {
  const _PostsHere({
    required this.place,
    required this.sport,
    required this.posts,
  });
  final SportPlace place;
  final String? sport;
  final List<RecruitmentPreview> posts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final here = [
      for (final p in postsAtPlace(place, posts))
        if (sport == null || p.sport == sport) p,
    ];
    return Column(
      key: ValueKey('place-posts-${place.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          '이 장소의 모집글 ${here.length}개',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        if (here.isEmpty)
          AppText(
            '아직 이 장소에서 열린 모집이 없어요. 아래에서 첫 모집글을 써보세요.',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        for (final post in here)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              key: ValueKey('place-post-${post.id}'),
              dense: true,
              leading: Icon(
                sportIcon(post.sport),
                color: sportColor(post.sport),
              ),
              title: Text(
                post.isDemo || post.id.startsWith('sample-member-')
                    ? context.tr(post.title)
                    : post.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: AppText(
                post.time,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: AppText(
                post.peopleLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () {
                final router = GoRouter.of(context);
                Navigator.of(context).pop();
                router.push('/community/posts/${post.id}');
              },
            ),
          ),
      ],
    );
  }
}
