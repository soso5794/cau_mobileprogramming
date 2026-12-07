import 'package:exercise_assist/l10n/app_localizations.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import 'weather_forecast.dart';
import 'weather_region_search.dart';

/// The live weather screen's inline search: the bundled administrative regions,
/// automatic suggestions after two characters, and explicit result selection.
class WeatherRegionSearchField extends StatefulWidget {
  const WeatherRegionSearchField({
    super.key,
    required this.onSelected,
    this.search,
  });

  final ValueChanged<WeatherPlace> onSelected;
  final WeatherRegionSearch? search;

  @override
  State<WeatherRegionSearchField> createState() =>
      _WeatherRegionSearchFieldState();
}

class _WeatherRegionSearchFieldState extends State<WeatherRegionSearchField> {
  final _query = TextEditingController();
  late final _regionSearch = widget.search ?? WeatherRegionSearch();
  List<WeatherPlace>? _matches;
  String? _searchError;
  bool _searching = false;
  int _searchRequest = 0;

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

  void _select(WeatherPlace place) {
    ++_searchRequest;
    FocusScope.of(context).unfocus();
    _query.text = place.name;
    setState(() {
      _matches = null;
      _searching = false;
      _searchError = null;
    });
    widget.onSelected(place);
  }

  @override
  void dispose() {
    ++_searchRequest;
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('weather-region-query'),
          controller: _query,
          maxLength: 80,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: context.tr('지역 검색 (시·군·구·읍·면·동)'),
            hintText: context.tr('서울특별시 동작구 흑석동'),
            counterText: context.trOrNull(''),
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
        if (_searchError != null)
          AppText(
            _searchError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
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
              onTap: () => _select(place),
            ),
          if (_matches!.length == 20)
            const AppText('원하는 지역이 없다면 구·동 이름을 더 입력해주세요.'),
        ],
      ],
    ),
  );
}
