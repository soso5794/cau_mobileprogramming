import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../routing/app_routes.dart';
import '../models/sport_icons.dart';
import '../theme/app_theme.dart';
import '../shared/input_limits.dart';

/// PDF 3페이지 ⑤: 자주 가는 운동 위치 여러 개를 저장 (입력 가능)
/// ⑥ 위치를 고르면 분석 대상을 저장하고 /analysis로 이동한다.
class LocationScreen extends StatefulWidget {
  // [4강] 앞 화면에서 생성자로 넘겨받는 데이터
  final String sport;

  const LocationScreen({super.key, required this.sport});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    if (InputLimits.exceeds(text, InputLimits.location)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('장소명은 ${InputLimits.location}자 이내로 입력해주세요.')),
      );
      return;
    }
    final app = context.read<AppState>();
    bool ok = false;
    try {
      ok = await app.addLocation(widget.sport, text);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: AppText('장소를 저장하지 못했어요. 입력을 확인한 뒤 다시 시도해주세요.')),
      );
      return;
    }
    if (!mounted) return;
    if (ok) {
      _controller.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText(app.members.error ?? '장소를 1~120자로 입력해주세요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sport = widget.sport; // StatefulWidget에서는 widget.xxx 로 생성자 값을 읽는다
    final vm = context.watch<AppState>().members;
    final locations = context.watch<AppState>().locationsOf(sport);
    final color = sportColor(sport);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Row(
          children: [
            Icon(sportIcon(sport), color: color),
            const SizedBox(width: 8),
            AppText(
              '$sport 위치',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (vm.error != null)
              AppText(vm.error!, style: TextStyle(color: scheme.error)),
            AppText(
              '자주 가는 $sport 위치를\n입력해주세요.',
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AppText(
              '위치를 누르면 해당 위치의 운동 분석으로 이동합니다.',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),

            // 위치 입력창 (PDF: 📍 여의도 ....) + 추가 버튼
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    maxLength: InputLimits.location,
                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    decoration: appInputDecoration(
                      context,
                      hint: '예) 여의도 한강공원',
                      icon: Icons.location_on_outlined,
                    ),
                    onSubmitted: (_) => _add(),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 56,
                  width: 56,
                  child: FilledButton(
                    onPressed: _add,
                    style: FilledButton.styleFrom(
                      backgroundColor: color, // 운동 색으로 버튼 칠하기
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(56, 56),
                    ),
                    child: const Icon(Icons.add_rounded, size: 28),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 저장된 위치 목록 (1. 영등포 2. 흑석동 3. 당산 ...)
            Expanded(
              child: locations.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.map_outlined,
                            size: 72,
                            color: scheme.outlineVariant,
                          ),
                          const SizedBox(height: 8),
                          AppText(
                            '아직 저장된 위치가 없어요.',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: locations.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final loc = locations[i];
                        return SectionCard(
                          padding: EdgeInsets.zero,
                          // 투명 Material: ListTile 눌림 효과(물결)가 카드 위에 보이도록
                          child: Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              leading: CircleAvatar(
                                backgroundColor: color.withAlpha(40),
                                foregroundColor: color,
                                child: AppText(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              title: AppText(
                                loc,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              subtitle: const AppText('눌러서 운동 분석 보기'),
                              trailing: IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: scheme.error,
                                ),
                                onPressed: () => context
                                    .read<AppState>()
                                    .removeLocation(sport, loc),
                              ),
                              // 직접 URL 진입도 동일한 분석 화면으로 연결한다.
                              onTap: () {
                                context.read<AppState>().selectTarget(
                                  sport,
                                  loc,
                                );
                                context.go(AppRoutes.analysisPage);
                              },
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
