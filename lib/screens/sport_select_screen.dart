import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../community/community_data.dart';
import '../community/recruitment_card.dart';
import '../community/recruitment_matcher.dart';
import '../community/my_group_history.dart';
import '../group_merge/merge_model.dart';
import '../group_merge/merge_screen.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import '../recruitment/sport_fields.dart';
import '../routing/app_routes.dart';

/// Single discovery page; the old sport links open the same page prefiltered.
class SportSelectScreen extends StatelessWidget {
  const SportSelectScreen({super.key, this.initialSport});
  final String? initialSport;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return _Discovery(key: ValueKey('${app.loginId}:$initialSport'), initialSport: initialSport);
  }
}

class _Discovery extends StatefulWidget {
  const _Discovery({super.key, this.initialSport});
  final String? initialSport;
  @override
  State<_Discovery> createState() => _DiscoveryState();
}

class _DiscoveryState extends State<_Discovery> {
  bool _showMine = false;
  String? _sport;
  DateTime? _date;
  final _values = <String, String>{};
  static const _specific = {'모집 포지션','목표 페이스','목표 거리','경기 방식','운동 방식','작성자 실력','작성자 선수 경험','작성자 주발','작성자 선호 형태'};
  static const _images = {'농구':'basketball', '런닝':'running', '축구':'soccer'};
  @override
  void initState() { super.initState(); _sport = widget.initialSport; }

  void _chooseSport(String? value) => setState(() {
    _sport = value;
    _values.removeWhere((k, _) => _specific.contains(k));
  });
  Future<void> _options(String key, List<String> values) async {
    final chosen = await showModalBottomSheet<String>(context: context, builder: (context) => SafeArea(child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
      Text(key, style: Theme.of(context).textTheme.titleLarge),
      for (final value in ['', ...values]) ListTile(title: Text(value.isEmpty ? '전체' : value), trailing: (_values[key] ?? '') == value ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(context, value)),
    ])));
    if (mounted && chosen != null) setState(() { if (chosen.isEmpty) { _values.remove(key); } else { _values[key] = chosen; } });
  }
  Future<void> _textFilter(String key, String? suggested) async {
    var draft = _values[key] ?? '';
    final value = await showDialog<String>(context: context, builder: (context) => AlertDialog(title: Text(key), content: TextFormField(initialValue: draft, onChanged: (v) => draft = v, decoration: InputDecoration(hintText: suggested?.isNotEmpty == true ? suggested : '검색어 입력'), maxLength: 120), actions: [TextButton(onPressed: () => Navigator.pop(context,''), child: const Text('전체')), TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')), FilledButton(onPressed: () => Navigator.pop(context, draft.trim()), child: const Text('적용'))]));
    if (mounted && value != null) setState(() { if (value.isEmpty) { _values.remove(key); } else { _values[key] = value; } });
  }
  Widget _chip(String key, VoidCallback onTap) => InputChip(label: Text(_values.containsKey(key) ? '$key: ${_values[key]}' : key), selected: _values.containsKey(key), onPressed: onTap, onDeleted: _values.containsKey(key) ? () => setState(() => _values.remove(key)) : null, avatar: _values.containsKey(key) ? null : const Icon(Icons.expand_more, size: 16));

  Future<void> _create() async {
    final sport = (_showMine ? null : _sport) ?? await showModalBottomSheet<String>(context: context, builder: (context) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [const ListTile(title: Text('모집 종목 선택')), for (final s in RecruitmentMatcher.sports) ListTile(leading: Icon(sportIcon(s)), title: Text(s), onTap: () => Navigator.pop(context,s))])));
    if (!mounted || sport == null) return;
    context.push(AppRoutes.recruitmentCreate(sport));
  }

  Widget _myCard(RecruitmentPreview p, {required bool own, required DateTime now}) {
    final vm = context.watch<AppState>().members;
    final input = p.recruitmentInput!;
    final canMerge = own && isShortGroup(p, now);
    final requests = vm.operations.mergeRequests.where((r) =>
        r.requiredIds.contains(vm.profile?.id) &&
        (r.postIds.contains(p.id) || p.id == 'merged-${r.id}')).toList();
    final pending = requests.where((r) => r.state == 'pending').length;
    final status = p.merged ? '병합 확정' : !input.start.isAfter(now) ? '운동 진행 시간' :
        own ? (p.attendees.length >= input.maxPeople ? '모집 완료' : '모집 중') : '참가 신청 완료';
    return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(contentPadding: EdgeInsets.zero, key: Key('my-group-${p.id}'),
          leading: Icon(sportIcon(p.sport)), title: Text(p.title),
          subtitle: Text('$status · ${p.peopleLabel}\n${p.time}\n${p.place}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/community/posts/${p.id}')),
        if (own && !p.merged) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(value: (p.attendees.length / input.maxPeople).clamp(0.0, 1.0).toDouble()),
          if (canMerge) FilledButton.tonalIcon(
            key: Key('my-merge-${p.id}'),
            onPressed: () => openMergeRecommendations(context, p.id),
            icon: const Icon(Icons.auto_awesome), label: const Text('모집글 병합')),
          if (!canMerge && input.allowMerge && input.location == null && input.start.isAfter(now))
            const Text('병합 추천에는 지도 위치가 필요해요.'),
        ],
        if (requests.isNotEmpty) OutlinedButton.icon(
          key: Key('my-merge-inbox-${p.id}'),
          onPressed: () => openMergeInbox(context, postId: p.id),
          icon: const Icon(Icons.inbox_outlined),
          label: Text(pending > 0 ? '병합 요청 $pending개' : '병합 내역')),
      ]),
    ));
  }

  List<Widget> _myGroups(AppState app, DateTime now) {
    final vm = app.members;
    final id = vm.profile?.id;
    if (id == null) return [const Text('로그인 후 내 모임을 확인할 수 있어요.')];
    final own = MyGroupHistory.upcoming(vm.operations.posts, id, now, own: true);
    final joined = MyGroupHistory.upcoming(vm.operations.posts, id, now, own: false);
    final visibleIds = {...own.map((p) => p.id), ...joined.map((p) => p.id)};
    final unmatched = vm.operations.mergeRequests.any((r) => r.requiredIds.contains(id) &&
        !r.postIds.any(visibleIds.contains) && !visibleIds.contains('merged-${r.id}'));
    return [
      Row(children: [Expanded(child: Text('내가 만든 모집글', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
        TextButton(key: const Key('my-mates'), onPressed: () => context.push(AppRoutes.mates), child: const Text('운동 메이트 ›'))]),
      if (own.isEmpty) const ListTile(title: Text('예정된 내 모집글이 없어요.')),
      for (final p in own) _myCard(p, own: true, now: now),
      const Divider(height: 24),
      Text('내가 참여한 모집글', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      const Text('참가 신청한 예정·진행 중 모임', style: TextStyle(fontSize: 12)),
      const SizedBox(height: 8),
      if (joined.isEmpty) const ListTile(title: Text('참가 신청한 예정 모임이 없어요.')),
      for (final p in joined) _myCard(p, own: false, now: now),
      if (unmatched) TextButton.icon(onPressed: () => openMergeInbox(context), icon: const Icon(Icons.inbox_outlined), label: const Text('종료된 모임의 병합 요청 및 내역')),
      const Divider(height: 24),
      ListTile(key: const Key('my-workout-history'), contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.history), title: const Text('이전 운동 내역'), subtitle: const Text('최근 30일'), trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MyWorkoutHistoryScreen()))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vm = app.members;
    final profile = vm.profile;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final posts = vm.operations.posts;
    final filter = RecruitmentFilter(sport: _sport, date: _date, values: _values);
    final results = RecruitmentMatcher.search(posts: posts, filter: filter, me: profile, profiles: vm.matchingProfiles, now: now);
    final days = List.generate(30, (i) => DateTime(now.year,now.month,now.day+i));
    final specific = sportFields[_sport] ?? const <String,List<String>>{};
    final options = <String,List<String>>{
      '시간대': RecruitmentMatcher.times,
      '운동 시간': RecruitmentMatcher.durations,
      '운동 강도': const ['가볍게','보통','강하게'],
      '작성자 운동 목적': RecruitmentMatcher.purposes,
      '작성자 운동 횟수': RecruitmentMatcher.frequencies,
      if (_sport == '농구' || _sport == '축구') ...{'작성자 실력': RecruitmentMatcher.skills, '작성자 선수 경험': RecruitmentMatcher.backgrounds},
      ...specific,
      if (_sport == '축구') ...{'작성자 선호 형태': const ['축구','풋살','둘 다'], if (!vm.sharedMode) '작성자 주발': const ['오른발','왼발','양발']},
    };
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: SizedBox(width: 62, height: 62, child: FloatingActionButton(
        key: const Key('recruitment-create'), heroTag: null,
        shape: const CircleBorder(), backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary, tooltip: '모집글 작성',
        onPressed: _create, child: const Icon(Icons.add, size: 28))),
      body: Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Row(children: [
          Expanded(child: TextButton(key: const Key('match-find-posts'), onPressed: () => setState(() => _showMine = false),
            child: Text('모임 찾기', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: !_showMine ? scheme.primary : scheme.onSurfaceVariant)))),
          Expanded(child: TextButton(key: const Key('match-my-posts'), onPressed: () => setState(() => _showMine = true),
            child: Text('내 모임', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _showMine ? scheme.primary : scheme.onSurfaceVariant)))),
        ])),
        Row(children: [for (final mine in [false,true]) Expanded(child: Container(height: 3, color: _showMine == mine ? scheme.primary : scheme.outlineVariant))]),
        Expanded(child: ListView(key: PageStorageKey(_showMine ? 'my-groups-list' : 'find-groups-list'), padding: const EdgeInsets.fromLTRB(16,8,16,96), children: [
        if (_showMine) ..._myGroups(app, now) else ...[
      Row(children: [Text('종목', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)), const Spacer(), TextButton(key: const Key('match-all-sports'), onPressed: _sport == null ? null : () => _chooseSport(null), child: const Text('전체 종목'))]),
      SizedBox(height: 150, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: RecruitmentMatcher.sports.length, separatorBuilder: (_,_) => const SizedBox(width: 10), itemBuilder: (context,index) {
        final sport = RecruitmentMatcher.sports[index]; final selected = _sport == sport;
        return Semantics(button:true, selected:selected, label:sport, child: InkWell(key: Key('community-sport-$sport'), borderRadius: BorderRadius.circular(13), onTap: () => _chooseSport(selected ? null : sport), child: Container(width: 112, decoration: BoxDecoration(border: Border.all(color: selected ? scheme.primary : Colors.transparent,width: 3), borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.all(2), child: ClipRRect(borderRadius: BorderRadius.circular(9), child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/sports/${_images[sport]}.jpg', fit: BoxFit.cover, errorBuilder: (_,_,_) => ColoredBox(color: scheme.primaryContainer,child: Icon(sportIcon(sport),size:48))),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter,end: Alignment.bottomCenter,colors:[Colors.transparent,Colors.black87],stops:[.45,1]))),
          Positioned(left:4,right:4,bottom:10,child: Text(sport == '런닝' ? '러닝' : sport,textAlign:TextAlign.center,maxLines:1,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:17))),
          if (selected) const Positioned(right:5,top:5,child: Icon(Icons.check_circle,color:Colors.white)),
        ])))));
      })),
      const SizedBox(height: 12),
      Row(children:[Text('날짜',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),const Spacer(),TextButton(key:const Key('match-all-dates'),onPressed:_date == null ? null : () => setState(()=>_date=null),child:const Text('전체 날짜'))]),
      SizedBox(height: 42 + MediaQuery.textScalerOf(context).scale(40), child: ListView.separated(scrollDirection:Axis.horizontal,itemCount:days.length,separatorBuilder:(_,_)=>const SizedBox(width:6),itemBuilder:(context,i){
        final d=days[i]; final selected=_date != null && RecruitmentMatcher.sameDay(d,_date!); final color=selected?scheme.onPrimary:d.weekday==7?scheme.error:d.weekday==6?Colors.blue:scheme.onSurface;
        return Semantics(button:true,selected:selected,label:'${d.month}월 ${d.day}일',child: InkWell(key:Key('match-date-${d.year}-${d.month}-${d.day}'),borderRadius:BorderRadius.circular(12),onTap:()=>setState(()=>_date=selected?null:d),child: Container(width:76,padding:const EdgeInsets.symmetric(vertical:8,horizontal:4),decoration:BoxDecoration(color:selected?scheme.primary:scheme.surfaceContainerLow,borderRadius:BorderRadius.circular(12)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text('${d.month}.${d.day}',maxLines:1,style:TextStyle(color:color,fontWeight:FontWeight.bold)),Text(AppState.weekdays[d.weekday-1],style:TextStyle(color:color))]))));
      })),
      if (_date != null && !days.any((d)=>RecruitmentMatcher.sameDay(d,_date!))) Text('선택: ${_date!.year}.${_date!.month}.${_date!.day}'),
      Align(alignment:Alignment.centerRight,child: TextButton.icon(onPressed:() async { final picked=await showDatePicker(context:context,firstDate:DateTime(now.year,now.month,now.day),lastDate:DateTime(now.year+2,12,31),initialDate:_date??now); if(mounted&&picked!=null)setState(()=>_date=picked); }, icon:const Icon(Icons.calendar_month,size:18),label:const Text('다른 날짜'))),
      Row(children:[const Icon(Icons.tune,size:20),const SizedBox(width:6),const Text('필터',style:TextStyle(fontWeight:FontWeight.bold)),const Spacer(),if(filter.active)TextButton(key:const Key('match-reset'),onPressed:()=>setState((){_sport=null;_date=null;_values.clear();}),child:const Text('초기화'))]),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [_chip('지역',()=>_textFilter('지역',profile?.common['region'])), const SizedBox(width: 6), _chip('장소',()=>_textFilter('장소',profile?.common['place'])), for(final entry in options.entries) ...[const SizedBox(width:6), _chip(entry.key,()=>_options(entry.key,entry.value))]])),
      if (_values.isNotEmpty) Padding(padding: const EdgeInsets.only(top:8), child: Text(_values.entries.map((e)=>'${e.key}: ${e.value}').join(' · '))),
      const SizedBox(height:8),
      Text('작성자 조건은 공개 운동 프로필 기준이며, 정보가 없는 글은 해당 필터에서 제외돼요. 종목별 필터는 종목을 선택하면 표시돼요.',style:Theme.of(context).textTheme.bodySmall?.copyWith(color:scheme.onSurfaceVariant)),
      const SizedBox(height:14),
      Row(children: [Icon(Icons.auto_awesome, color: scheme.primary, size: 18), const SizedBox(width: 6), Expanded(child: Text(filter.active ? '선택 조건 · 프로필 적합도순' : '내 프로필을 기반으로 추천했어요.', style: TextStyle(color: scheme.primary, fontSize: 12, fontWeight: FontWeight.w600)))]),
      const SizedBox(height: 14),
      Text('${filter.active?'검색 결과':'추천 모집'} ${results.length}개',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      if(results.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:24),child:Text('조건에 맞는 모집글이 없어요. 종목·날짜·필터를 조정해보세요.')),
      for(final r in results) ...[
        if(r.reasons.isNotEmpty) Padding(padding:const EdgeInsets.fromLTRB(8,8,8,4),child:Text(r.reasons.take(3).join(' · '),style:TextStyle(color:scheme.primary,fontSize:12,fontWeight:FontWeight.w700))),
        RecruitmentCard(post:r.post),
      ],
        ],
      ])),
    ]))),
    );
  }
}
