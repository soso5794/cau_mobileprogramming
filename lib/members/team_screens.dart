import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_state.dart';
import '../ranking/ranking_data.dart';
import 'member_widgets.dart';

class MemberTeamsScreen extends StatelessWidget {
  const MemberTeamsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final p = vm.profile;
    if (p == null) return const SizedBox.shrink();
    final serverDemo = vm.sharedMode && p.isDemo;
    final teams = vm.operations.sportRankings
        .where((entry) => entry.sport != RankingSport.running && entry.memberIds.contains(p.id))
        .toList();
    final runs = vm.operations.sportRankings
        .where((entry) => entry.sport == RankingSport.running && entry.ownerId == p.id)
        .toList();
    return MemberPage(
      title: '내 팀·크루',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MemberHeading(
            serverDemo ? 'DEMO · 공용 서버 체험 팀' : p.isDemo ? 'DEMO · 내 팀' : '함께할 팀을 만나보세요',
            serverDemo
                ? '시연용 팀·랭킹 데이터는 서버에 저장된 개인 체험 공간에서 불러옵니다.'
                : p.isDemo
                    ? '이 계정의 팀 예시 데이터입니다.'
                    : '아직 소속된 팀이 없어요. 팀 기능 연동 후 여기에 표시돼요.',
          ),
          if (serverDemo) ...[
            if (teams.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('선택한 종목의 시연 팀이 아직 없어요.'))),
            for (final team in teams)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(child: Text(team.name, style: Theme.of(context).textTheme.titleLarge)),
                        const Chip(label: Text('DEMO')),
                      ]),
                      Text('${team.sport.label} · ${team.memberIds.length}명 · ${team.games}경기'),
                      Text('${team.wins}승 ${team.draws}무 ${team.losses}패 · ${team.valueLabel}'),
                      Text('${p.common['region'] ?? '서울'} · 시연용 팀 데이터'),
                      const Text('실제 대회 참가나 시설 예약을 의미하지 않는 체험 데이터입니다.'),
                    ],
                  ),
                ),
              ),
            for (final run in runs)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('나의 러닝 기록', style: Theme.of(context).textTheme.titleLarge),
                      Text('${run.distance?.label ?? '러닝'} · ${run.valueLabel}'),
                      Text('달성일 ${run.achievedAt == null ? '-' : formatRankingDate(run.achievedAt!)}'),
                    ],
                  ),
                ),
              ),
          ] else if (p.isDemo)
            for (final sport in p.sports)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('$sport ${sport == '런닝' ? '모닝 크루' : '캠퍼스 팀'}', style: Theme.of(context).textTheme.titleLarge),
                      const Text('DEMO · 예시 팀'),
                      const SizedBox(height: 12),
                      Text('${p.common['region'] ?? '서울'} · 정기 활동 주 1회'),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({super.key});
  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  String _filter = '전체';
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AppState>().members;
    final p = vm.profile;
    if (p == null) return const SizedBox.shrink();
    final rows = p.isDemo
        ? [
            (
              id: 'pending',
              name: '주말 운동 메이트',
              status: p.cancelledApplications.contains('pending') ? '취소' : '대기',
            ),
            (id: 'approved', name: '캠퍼스 스포츠', status: '승인'),
            (id: 'rejected', name: '지역 교류 크루', status: '거절'),
          ]
        : <({String id, String name, String status})>[];
    final visible = rows
        .where((r) => _filter == '전체' || r.status == _filter)
        .toList();
    return MemberPage(
      title: '팀 가입신청 현황',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p.isDemo) Text(vm.sharedMode
              ? 'DEMO · 신청 상태는 개인별 공용 서버 체험 공간에 저장돼요.'
              : 'DEMO · 신청 상태와 취소는 이 기기에 저장돼요.'),
          ChoiceGroup(
            label: '신청 상태',
            options: const ['전체', '대기', '승인', '거절', '취소'],
            selected: {_filter},
            onSelected: (v) => setState(() => _filter = v),
          ),
          if (visible.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('해당하는 가입신청이 없어요.'),
              ),
            ),
          for (final r in visible)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(r.name, style: Theme.of(context).textTheme.titleLarge),
                    Text('상태: ${r.status}'),
                    if (r.status == '대기')
                      OutlinedButton(
                        key: const Key('cancel-application'),
                        onPressed: vm.busy
                            ? null
                            : () async {
                                final yes = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('가입신청을 취소할까요?'),
                                    content: const Text(
                                      'DEMO 신청 내역을 취소 상태로 바꿔요.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('돌아가기'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('신청 취소'),
                                      ),
                                    ],
                                  ),
                                );
                                if (yes == true && mounted) {
                                  await vm.cancelApplication(r.id);
                                }
                              },
                        child: const Text('가입신청 취소'),
                      ),
                  ],
                ),
              ),
            ),
          MemberError(vm),
        ],
      ),
    );
  }
}
