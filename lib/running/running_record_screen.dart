import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../map/map_attribution.dart';
import '../map/resilient_tile_layer.dart';
import '../models/app_state.dart';
import '../routing/app_routes.dart';
import 'running_record.dart';
import 'running_record_controller.dart';

class RunningRecordScreen extends StatelessWidget {
  const RunningRecordScreen({super.key});
  Future<void> _import(
    BuildContext context,
    RunningRecordController controller,
  ) async {
    final ok = await controller.findCandidates();
    if (ok && context.mounted) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _ImportScreen(controller: controller),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppState>().runningRecords;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const AppText('러닝 기록'),
          leading: IconButton(
            tooltip: context.tr('내정보'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go(AppRoutes.me),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                FilledButton.icon(
                  key: const Key('start-running-from-records'),
                  onPressed: () => context.push(AppRoutes.runningSession),
                  icon: const Icon(Icons.directions_run),
                  label: const AppText('직접 러닝 측정'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('import-running-records'),
                  onPressed: controller.busy
                      ? null
                      : () => _import(context, controller),
                  icon: const Icon(Icons.download),
                  label: const AppText('기록 가져오기'),
                ),
                if (kIsWeb || defaultTargetPlatform != TargetPlatform.android)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: AppText('기록 가져오기는 Android 앱에서 사용할 수 있어요.'),
                  ),
                if (controller.busy) const LinearProgressIndicator(),
                if (controller.records.any((r) => r.isExample))
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: AppText('테스트용 예시 기록 3개가 포함되어 있어요.'),
                  ),
                _Failure(
                  controller: controller,
                  retry: controller.retryImport
                      ? () => _import(context, controller)
                      : controller.reload,
                ),
                if (!controller.busy && controller.records.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: AppText(
                      '저장된 러닝 기록이 없어요. 직접 측정하거나 GPS 경로가 있는 기록을 가져와보세요.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final r in controller.records)
                  _RecordTile(
                    record: r,
                    onTap: controller.busy
                        ? null
                        : () => context.push(
                            '${AppRoutes.runningRecords}/${Uri.encodeComponent(r.id)}',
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

class _ImportScreen extends StatefulWidget {
  const _ImportScreen({required this.controller});
  final RunningRecordController controller;
  @override
  State<_ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<_ImportScreen> {
  late final scope = widget.controller.scope;
  String? message;
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        if (c.scope != scope) {
          return const Scaffold(
            body: Center(child: AppText('계정이 바뀌었어요. 기록 화면을 다시 열어주세요.')),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const AppText('기록 가져오기')),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const AppText(
                '최근 30일의 러닝 기록',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 20),
              ),
              const SizedBox(height: 8),
              const AppText('기록을 선택하면 GPS 경로 접근을 요청해요. 경로가 없는 기록은 저장하지 않아요.'),
              if (c.busy) const LinearProgressIndicator(),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: AppText(message!),
                ),
              _Failure(
                controller: c,
                retry: () async {
                  await c.findCandidates();
                },
              ),
              if (c.candidates.isEmpty) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: AppText(
                    '가져올 수 있는 GPS 러닝 기록이 없어요. 운동 앱의 Health Connect 동기화 설정을 확인해주세요.',
                  ),
                ),
                OutlinedButton(
                  onPressed: c.busy
                      ? null
                      : () async {
                          await c.findCandidates();
                        },
                  child: const AppText('다시 조회'),
                ),
              ],
              for (final r in c.candidates)
                _RecordTile(
                  record: r,
                  onTap: c.busy
                      ? null
                      : () async {
                          final ok = await c.importRecord(r.id);
                          if (mounted && c.scope == scope) {
                            setState(() => message = ok ? '기록을 저장했어요.' : null);
                          }
                        },
                ),
            ],
          ),
        );
      },
    );
  }
}

class RunningRecordDetailScreen extends StatefulWidget {
  @visibleForTesting
  static TileProvider? tileProvider;
  const RunningRecordDetailScreen({super.key, required this.id});
  final String id;
  @override
  State<RunningRecordDetailScreen> createState() =>
      _RunningRecordDetailScreenState();
}

class _RunningRecordDetailScreenState extends State<RunningRecordDetailScreen> {
  RunningRecordController? controller;
  Future<RunningRecord?>? record;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.watch<AppState>().runningRecords;
    if (controller != next || record == null) {
      controller = next;
      record = Future.microtask(() => next.detail(widget.id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const AppText('러닝 상세'),
      leading: IconButton(
        tooltip: context.tr('러닝 기록'),
        icon: const Icon(Icons.arrow_back),
        onPressed: () => context.go(AppRoutes.runningRecords),
      ),
    ),
    body: FutureBuilder<RunningRecord?>(
      future: record,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final r = snap.data;
        if (r == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(controller?.error ?? '기록을 찾을 수 없어요. 목록을 다시 확인해주세요.'),
                  TextButton(
                    onPressed: () =>
                        setState(() => record = controller!.detail(widget.id)),
                    child: const AppText('다시 시도'),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppText(r.title, style: Theme.of(context).textTheme.titleLarge),
            if (r.isExample) const AppText('테스트용 예시 기록 · 경로와 수치는 가상 데이터예요.'),
            AppText(r.dateLabel),
            const SizedBox(height: 16),
            _Metrics(record: r),
            const SizedBox(height: 8),
            AppText(
              r.isMeasured
                  ? '휴대폰 GPS로 직접 측정한 기록이에요. 운동 시간과 평균 페이스는 일시정지를 제외한 시간 기준이에요.'
                  : '총 시간은 시작부터 종료까지의 경과 시간이며, 평균 페이스는 총 시간 기준이에요.',
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 340,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: RunningRouteMap(record: r),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.record});
  final RunningRecord record;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 24,
    runSpacing: 10,
    children: [
      AppText('거리 ${record.distanceLabel}'),
      AppText(
        '${record.isMeasured ? '운동 시간' : '총 시간'} ${record.durationLabel}',
      ),
      AppText('평균 페이스 ${record.paceLabel}'),
    ],
  );
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record, this.onTap});
  final RunningRecord record;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(14),
      onTap: onTap,
      title: AppText(
        record.title,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (record.isExample) const AppText('예시 기록'),
          if (record.isMeasured) const AppText('휴대폰 GPS 직접 측정'),
          AppText(record.dateLabel),
          const SizedBox(height: 8),
          _Metrics(record: record),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
    ),
  );
}

class _Failure extends StatelessWidget {
  const _Failure({required this.controller, required this.retry});
  final RunningRecordController controller;
  final Future<void> Function() retry;
  @override
  Widget build(BuildContext context) => controller.error == null
      ? const SizedBox.shrink()
      : Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(controller.error!),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: controller.busy ? null : retry,
                      child: const AppText('다시 시도'),
                    ),
                    if (controller.canOpenSettings)
                      TextButton(
                        onPressed: controller.busy
                            ? null
                            : controller.openSettings,
                        child: const AppText('설정 열기'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
}

class RunningRouteMap extends StatefulWidget {
  const RunningRouteMap({super.key, required this.record});
  final RunningRecord record;
  @override
  State<RunningRouteMap> createState() => _RouteMapState();
}

// A saved route needs a single map. Repeating worlds trigger the polyline
// painter's world-copy loop in the web debug renderer (flutter_map 8.3.2).
class _RunningRouteCrs extends Epsg3857 {
  const _RunningRouteCrs();
  @override
  bool get replicatesWorldLongitude => false;
}

class _RouteMapState extends State<RunningRouteMap> {
  bool failed = false;
  int attempt = 0;
  @override
  Widget build(BuildContext context) {
    final points = widget.record.route
        .map((p) => LatLng(p.latitude, p.longitude))
        .toList();
    final segments = <int, List<LatLng>>{};
    for (final p in widget.record.route) {
      (segments[p.segment] ??= []).add(LatLng(p.latitude, p.longitude));
    }
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            crs: const _RunningRouteCrs(),
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(points),
              padding: const EdgeInsets.all(32),
              maxZoom: 17,
            ),
          ),
          children: [
            TileLayer(
              tileProvider: RunningRecordDetailScreen.tileProvider,
              key: ValueKey(attempt),
              urlTemplate: mapTileUrl,
              userAgentPackageName: 'com.exerciseassist.team',
              errorTileCallback: (_, _, _) {
                if (!failed) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && !failed) setState(() => failed = true);
                  });
                }
              },
            ),
            PolylineLayer(
              polylines: [
                for (final segment in segments.values)
                  Polyline(
                    points: segment,
                    strokeWidth: 5,
                    color: Theme.of(context).colorScheme.primary,
                  ),
              ],
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: points.first,
                  child: const Icon(Icons.flag, color: Colors.green),
                ),
                Marker(
                  point: points.last,
                  child: const Icon(Icons.flag, color: Colors.red),
                ),
              ],
            ),
          ],
        ),
        if (failed)
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    const AppText(
                      '지도 배경을 불러오지 못했어요. 저장된 경로와 운동 수치는 계속 볼 수 있어요.',
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        failed = false;
                        attempt++;
                      }),
                      child: const AppText('지도 재시도'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const Positioned(bottom: 0, left: 0, right: 0, child: MapAttribution()),
      ],
    );
  }
}
