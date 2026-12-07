import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../weather/slot_weather.dart';
import '../weather/weather_forecast.dart';
import '../weather/weather_service.dart';
import 'recruitment_location.dart';

/// 모집글 작성 화면의 "이 장소·시간 날씨" 패널.
///
/// [6강 async] 버튼을 눌렀을 때만 예보를 받아온다(불필요한 요청을 줄이고, 결과가 늦어도 작성은 계속 가능).
/// 받은 예보로 시작 시각의 날씨·운동 지수를 보여주고, 비 예보면 같은 날 더 좋은 시간을 제안한다.
class SlotWeatherPanel extends StatefulWidget {
  const SlotWeatherPanel({
    super.key,
    required this.location,
    required this.sport,
    required this.start,
    required this.onUseTime,
  });
  final RecruitmentLocation location;
  final String sport;
  final DateTime start;
  final ValueChanged<DateTime>? onUseTime;

  @override
  State<SlotWeatherPanel> createState() => _SlotWeatherPanelState();
}

class _SlotWeatherPanelState extends State<SlotWeatherPanel> {
  Future<WeatherForecast>? _forecast;

  // 앱 공용 날씨 서비스(Open-Meteo 7일 예보)를 그대로 쓴다. 테스트에서는 가짜 서비스가 들어온다.
  WeatherService _service() => context.read<AppState>().weatherService;

  void _load() => setState(() {
    _forecast = _service().fetch(
      WeatherPlace(
        widget.location.name,
        widget.location.latitude,
        widget.location.longitude,
      ),
    );
  });

  /// 기기 시간대와 무관하게 한국 시간 HH:mm (weather_forecast.dart의 koreanWeatherTime과 같은 규칙)
  String _hhmm(DateTime t) => koreanWeatherTime(t).split(' ').last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final future = _forecast;
    Widget box(Widget child) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );

    if (future == null) {
      return OutlinedButton.icon(
        key: const Key('recruitment-check-weather'),
        onPressed: _load,
        icon: const Icon(Icons.wb_sunny_outlined),
        label: const AppText('이 장소·시간 날씨 확인'),
      );
    }
    return FutureBuilder<WeatherForecast>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return box(
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText('예보를 불러오는 중…'),
                SizedBox(height: 8),
                LinearProgressIndicator(),
              ],
            ),
          );
        }
        if (snap.hasError || !snap.hasData) {
          final e = snap.error;
          return box(
            Row(
              children: [
                Expanded(
                  child: AppText(
                    e is WeatherFailure ? e.message : '날씨를 불러오지 못했어요.',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
                TextButton(onPressed: _load, child: const AppText('다시 시도')),
              ],
            ),
          );
        }
        final slot = slotWeather(snap.data!, widget.sport, widget.start);
        if (slot.outOfRange) {
          return box(
            const AppText('예보는 지금부터 7일 이내 시간만 볼 수 있어요. 날짜가 가까워지면 다시 확인해주세요.'),
          );
        }
        final s = slot.sample!;
        final warn = slot.needsAlternative;
        return box(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                '${_hhmm(widget.start)} 예보 · ${s.temperature.toStringAsFixed(0)}° · '
                '강수 ${(s.rainProbability ?? 0).round()}% · 바람 ${s.wind.toStringAsFixed(1)}m/s',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (slot.score != null) ...[
                const SizedBox(height: 4),
                AppText('${widget.sport} 운동 지수 ${slot.score}점'),
              ],
              if (warn) ...[
                const SizedBox(height: 6),
                AppText(
                  slot.rainy
                      ? '비 예보가 있어요. 시간이나 장소를 바꿔보세요.'
                      : '운동하기 좋지 않은 날씨예요.',
                  style: TextStyle(
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (slot.better != null && widget.onUseTime != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('recruitment-better-time'),
                  onPressed: () =>
                      widget.onUseTime!(slot.better!.time.toLocal()),
                  icon: const Icon(Icons.schedule),
                  label: AppText(
                    '추천 시간 ${_hhmm(slot.better!.time)}로 바꾸기'
                    '${slot.betterScore == null ? '' : ' (${slot.betterScore}점)'}',
                  ),
                ),
              ],
              const SizedBox(height: 6),
              AppText(
                '예보는 바뀔 수 있어요. 확정된 모임 시간을 자동으로 바꾸지는 않아요.',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }
}
