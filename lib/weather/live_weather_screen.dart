import 'package:exercise_assist/l10n/app_localizations.dart';
import '../models/sport_icons.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../map/location_service.dart';
import 'weather_forecast.dart';
import 'weather_region_search.dart';
import 'weather_service.dart';

class LiveWeatherScreen extends StatefulWidget {
  const LiveWeatherScreen({
    super.key,
    required this.service,
    this.locationService = const GeolocatorLocationService(),
    this.regionSearch,
  });
  final WeatherService service;
  final LocationService locationService;
  final WeatherRegionSearch? regionSearch;
  @override
  State<LiveWeatherScreen> createState() => _LiveWeatherScreenState();
}

class _LiveWeatherScreenState extends State<LiveWeatherScreen> {
  WeatherPlace? _place;
  bool _usingCurrentLocation = true;
  bool _locating = false;
  String? _locationError;
  int _locationRequest = 0;
  final _query = TextEditingController();
  late final _regionSearch = widget.regionSearch ?? WeatherRegionSearch();
  List<WeatherPlace>? _matches;
  String? _searchError;
  bool _searching = false;
  int _searchRequest = 0;
  String _sport = ExerciseConditions.sports.first;
  int _hour = 0;
  Future<WeatherForecast>? _forecast;

  @override
  void initState() {
    super.initState();
    _useCurrentLocation();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    final request = ++_locationRequest;
    setState(() {
      _locating = true;
      _usingCurrentLocation = true;
      _locationError = null;
      _place = null;
      _forecast = null;
      _hour = 0;
    });
    try {
      final point = await widget.locationService.current().timeout(
        const Duration(seconds: 15),
      );
      if (!mounted || request != _locationRequest) return;
      setState(() {
        _locating = false;
        _place = WeatherPlace('현재 위치', point.latitude, point.longitude);
        _forecast = widget.service.fetch(_place!);
      });
    } catch (error) {
      if (!mounted || request != _locationRequest) return;
      setState(() {
        _locating = false;
        _locationError = error is LocationFailure
            ? error.message
            : '현재 위치를 확인하지 못했어요. GPS와 위치 권한을 확인해주세요.';
      });
    }
  }

  void _selectPlace(WeatherPlace place) {
    ++_locationRequest; // A late GPS response must not replace a chosen region.
    ++_searchRequest;
    FocusScope.of(context).unfocus();
    _query.text = place.name;
    setState(() {
      _locating = false;
      _usingCurrentLocation = false;
      _locationError = null;
      _place = place;
      _matches = null;
      _searching = false;
      _searchError = null;
      _hour = 0;
      _forecast = widget.service.fetch(place);
    });
  }

  void _refresh() {
    if (_usingCurrentLocation || _place == null) {
      _useCurrentLocation();
    } else {
      setState(() {
        _hour = 0;
        _forecast = widget.service.fetch(_place!);
      });
    }
  }

  Future<void> _search() async {
    final request = ++_searchRequest;
    setState(() {
      _searching = true;
      _searchError = null;
      _matches = null;
    });
    try {
      final matches = await _regionSearch.search(_query.text);
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _searching = false;
        _matches = matches;
      });
    } catch (error) {
      if (!mounted || request != _searchRequest) return;
      setState(() {
        _searching = false;
        _searchError = error is FormatException
            ? error.message
            : '지역 목록을 불러오지 못했어요. 다시 검색해주세요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: FutureBuilder<WeatherForecast>(
        future: _forecast,
        builder: (context, snapshot) {
          final loading =
              _locating ||
              (_forecast != null &&
                  snapshot.connectionState != ConnectionState.done);
          return ListView(
            key: const Key('live-weather-scroll'),
            padding: const EdgeInsets.all(20),
            children: [
              AppText(
                '어디서, 언제 운동할까요?',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const AppText('현재 위치 또는 검색한 지역의 현재 날씨와 24시간 예보를 조회해요.'),
              const SizedBox(height: 20),
              if (_locating)
                Text(
                  context.tr('현재 위치를 확인하는 중…'),
                  key: const Key('weather-place'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('weather-current-location'),
                  onPressed: _locating ? null : _useCurrentLocation,
                  icon: const Icon(Icons.my_location),
                  label: const AppText('현재 위치 사용'),
                ),
              ),
              if (_locationError != null) ...[
                AppText(_locationError!),
                const AppText('현재 위치를 다시 시도하거나 아래에서 지역을 검색해주세요.'),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const Key('weather-region-query'),
                controller: _query,
                maxLength: 80,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: context.tr('지역 검색 (시·군·구·읍·면·동)'),
                  hintText: context.tr('서울특별시 동작구 흑석동'),
                  helperText: context.trOrNull(
                    '2자 이상 입력하면 추천 지역이 표시돼요. 예: 서울 / 동작구 / 흑석동',
                  ),
                  helperMaxLines: 2,
                  suffixIcon: IconButton.filledTonal(
                    key: const Key('weather-region-search'),
                    tooltip: context.tr('지역 검색'),
                    onPressed: _searching ? null : _search,
                    icon: const Icon(Icons.search),
                  ),
                ),
                onSubmitted: (_) => _search(),
                onChanged: (value) {
                  if (value.trim().length >= 2) {
                    unawaited(_search());
                    return;
                  }
                  ++_searchRequest;
                  setState(() {
                    _matches = null;
                    _searchError = null;
                    _searching = false;
                  });
                },
              ),
              if (_searching) const LinearProgressIndicator(),
              if (_searchError != null) AppText(_searchError!),
              if (_matches != null) ...[
                AppText(
                  _matches!.isEmpty
                      ? '검색 결과가 없어요. 시·구·동 이름을 확인해주세요.'
                      : '지역을 선택해주세요. 최대 20개까지 표시해요.',
                ),
                for (final place in _matches!)
                  ListTile(
                    key: ValueKey('weather-region-${place.name}'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.location_on_outlined),
                    title: AppText(place.name),
                    onTap: () => _selectPlace(place),
                  ),
                if (_matches!.length == 20)
                  const AppText('원하는 지역이 없다면 구·동 이름을 더 입력해주세요.'),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final sport in ExerciseConditions.sports)
                    ChoiceChip(
                      label: AppText(sport),
                      selected: _sport == sport,
                      selectedColor: sportSelectionColor(sport),
                      labelStyle:
                          _sport == sport && sportSelectionColor(sport) != null
                          ? TextStyle(
                              color: sportSelectionForeground(
                                sportSelectionColor(sport)!,
                              ),
                            )
                          : null,
                      checkmarkColor: sportSelectionColor(sport) == null
                          ? null
                          : sportSelectionForeground(
                              sportSelectionColor(sport)!,
                            ),
                      onSelected: (_) => setState(() => _sport = sport),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const Key('weather-refresh'),
                  onPressed: loading || _place == null ? null : _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const AppText('새로고침'),
                ),
              ),
              if (loading)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      AppText(
                        _locating ? 'GPS 위치를 확인하는 중…' : '선택한 장소의 날씨를 불러오는 중…',
                      ),
                    ],
                  ),
                )
              else if (_forecast != null && snapshot.hasError)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 40),
                        const SizedBox(height: 12),
                        AppText(
                          snapshot.error is WeatherFailure
                              ? (snapshot.error! as WeatherFailure).message
                              : '날씨를 불러오지 못했어요. 다시 시도해주세요.',
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _refresh,
                          child: const AppText('다시 시도'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_forecast != null && snapshot.hasData)
                ..._results(context, snapshot.data!),
              const SizedBox(height: 20),
              const AppText(
                '출처: Open-Meteo · CC BY 4.0\nhttps://open-meteo.com/',
              ),
              const AppText(
                '지역 좌표: 기상청 단기예보 행정구역 자료 (2026.10)\n'
                '검색한 지역은 대표 좌표 기준이에요. 현재 위치 사용 시 기기 좌표가 Open-Meteo로 전송돼요.',
              ),
              const SizedBox(height: 8),
              const AppText(
                '현재 날씨도 기상 모델 추정값이에요. 지수는 수업용 규칙이며 '
                '미세먼지·코트 점유·바닥 상태를 반영하지 않아요. 현장 이용 가능 여부는 별도로 확인해주세요.',
              ),
            ],
          );
        },
      ),
    ),
  );

  List<Widget> _results(BuildContext context, WeatherForecast data) {
    final scheme = Theme.of(context).colorScheme;
    final selected = data.hours[_hour];
    final evaluation = ExerciseConditions.evaluate(_sport, selected);
    final futureHours = data.hours
        .where((h) => !h.time.isBefore(data.current.time))
        .toList();
    final best = futureHours.isEmpty
        ? null
        : futureHours.reduce(
            (a, b) =>
                ExerciseConditions.evaluate(_sport, a).score >=
                    ExerciseConditions.evaluate(_sport, b).score
                ? a
                : b,
          );
    Widget metric(String label, String value) =>
        Chip(label: AppText('$label $value'));
    return [
      AppText(
        '${data.place.name} · 현재 날씨',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      AppText('기준 ${koreanWeatherTime(data.current.time)} KST'),
      Wrap(
        spacing: 8,
        children: [
          metric('기온', '${data.current.temperature.toStringAsFixed(1)}°C'),
          metric('습도', '${data.current.humidity.round()}%'),
          metric('바람', '${data.current.wind.toStringAsFixed(1)}m/s'),
        ],
      ),
      AppText(
        '조회 완료 ${koreanWeatherTime(data.fetchedAt)} KST',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 20),
      Card(
        color: scheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                '$_sport · ${koreanWeatherTime(selected.time)} 예보',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                context.tr('${evaluation.score} / 100'),
                key: const Key('weather-score'),
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const AppText('운동 환경지수 · 높을수록 날씨 조건이 양호'),
              const SizedBox(height: 8),
              AppText(
                '예상 기온 ${selected.temperature.toStringAsFixed(1)}°C · '
                '습도 ${selected.humidity.round()}%\n'
                '바람 ${selected.wind.toStringAsFixed(1)}m/s · '
                '시간당 강수 ${selected.precipitation.toStringAsFixed(1)}mm\n'
                '강수확률 ${selected.rainProbability!.round()}%',
              ),
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const AppText('지수 산정 이유'),
                children: [
                  for (final reason in evaluation.reasons)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AppText(reason),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      if (best != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: AppText(
            '앞으로 조회된 시간 중 최고 지수: ${koreanWeatherTime(best.time)} · '
            '${ExerciseConditions.evaluate(_sport, best).score}점\n'
            '이동 시간·운영 시간·조명은 반영하지 않아요.',
          ),
        ),
      const SizedBox(height: 8),
      AppText(
        '24시간 예보 · 시간을 눌러 비교',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const AppText('날짜와 시간은 모두 한국 시간(KST)이에요.'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (var i = 0; i < data.hours.length; i++)
            ChoiceChip(
              key: Key('weather-hour-$i'),
              label: AppText(
                '${koreanWeatherTime(data.hours[i].time)}\n'
                '${ExerciseConditions.evaluate(_sport, data.hours[i]).score}점',
              ),
              selected: i == _hour,
              onSelected: (_) => setState(() => _hour = i),
            ),
        ],
      ),
    ];
  }
}
