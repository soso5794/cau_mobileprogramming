import 'package:exercise_assist/league/league_screens.dart';
import 'package:exercise_assist/calendar/workout_calendar.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'support/member_test_support.dart';

Future<AppState> mountLeague(
  WidgetTester tester,
  Widget page, {
  double scale = 1,
}) async {
  final app = makeApp();
  await app.members.initialize();
  await app.members.useDemo('demo-basketball');
  await app.league.restore();
  await app.league.seedDemo();
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp(
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: page,
      ),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  return app;
}

void main() {
  testWidgets('tournament panel contains tournament list, schedule and create action', (tester) async {
    await mountLeague(tester, const Scaffold(body: TournamentManagementPanel()));
    expect(find.byKey(const Key('tournament-create')), findsOneWidget);
    expect(find.byKey(const Key('tournament-recent')), findsOneWidget);
    expect(find.text('등록 대회'), findsOneWidget);
    expect(find.text('등록 경기'), findsOneWidget);
    expect(find.text('대회 목록'), findsOneWidget);
    final tournamentScroll = find.descendant(
      of: find.byKey(const PageStorageKey<String>('ranking-tournament-panel')),
      matching: find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    ).first;
    await tester.scrollUntilVisible(
      find.text('경기 일정'),
      250,
      scrollable: tournamentScroll,
    );
    expect(find.text('경기 일정'), findsOneWidget);
    expect(find.text('전체 관리'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('team panel keeps team workflows separate from tournaments', (tester) async {
    await mountLeague(tester, const Scaffold(body: TeamManagementPanel()));
    expect(find.text('팀 찾기'), findsOneWidget);
    expect(find.text('팀 만들기'), findsOneWidget);
    expect(find.text('대회 목록'), findsNothing);
    expect(find.text('경기 일정'), findsNothing);
    expect(find.text('대회 만들기'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('team management page separates my teams and application tabs', (tester) async {
    await mountLeague(tester, const TeamManagementPage());
    expect(find.text('내 팀 (2)'), findsOneWidget);
    expect(find.textContaining('코트 우리 팀'), findsWidgets);

    await tap(tester, find.text('받은 신청 (0)'));
    expect(find.textContaining('받은 가입 신청이 없어요.'), findsOneWidget);

    await tap(tester, find.text('내 신청 (0)'));
    expect(find.textContaining('내가 보낸 가입 신청이 없어요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mate invitation keeps its sport and demo consent is explicitly marked',
    (tester) async {
      final app = await mountLeague(
        tester,
        Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => editLeague(
                c,
                'meeting',
                recipient: 'demo-other',
                sport: '자전거',
              ),
              child: const Text('제안'),
            ),
          ),
        ),
      );
      await tap(tester, find.text('제안'));
      await tester.enterText(find.byKey(const Key('league-name')), '한강 자전거');
      await tester.enterText(find.byKey(const Key('league-place')), '한강공원');
      await tap(tester, find.byKey(const Key('league-save')));
      final m = app.league.list('meetings').single;
      expect(m['sport'], '자전거');
      expect(
        app.league.events().where((e) => e.id == 'league-m-${m['id']}'),
        isEmpty,
      );
      expect(
        await app.league.respond(
          m['id'] as String,
          'accepted',
          simulation: true,
        ),
        isTrue,
      );
      expect(
        app.league
            .events()
            .singleWhere((e) => e.id == 'league-m-${m['id']}')
            .notes,
        contains('시뮬레이션'),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'captain enters score; explicit demo confirmation updates standings',
    (tester) async {
      final app = await mountLeague(
        tester,
        const LeagueScreen(kind: 'game', id: 'game-basketball-5'),
      );
      await tap(tester, find.text('경기 결과 입력 · 정정'));
      await tester.enterText(find.byKey(const Key('league-homeScore')), '55');
      await tester.enterText(find.byKey(const Key('league-awayScore')), '41');
      await tap(tester, find.byKey(const Key('league-save')));
      expect(find.textContaining('확인 대기'), findsWidgets);
      expect(app.league.standings().first.wins, 5);
      await tap(tester, find.text('DEMO 가상 운영자 확정'));
      expect(app.league.standings().first.wins, 6);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'tournament participation creates one calendar entry; detail is accessible',
    (tester) async {
      final app = await mountLeague(
        tester,
        const LeagueScreen(kind: 'tournament', id: 'upcoming'),
        scale: 2,
      );
      await tap(tester, find.text('개인 참가 · 캘린더 등록'));
      expect(
        app.calendarEvents.where((e) => e.id == 'league-t-upcoming').length,
        1,
      );
      await tap(tester, find.text('참가 취소'));
      expect(
        app.calendarEvents.where((e) => e.id == 'league-t-upcoming'),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'tournament editor uses an end date and time instead of an exercise duration',
    (tester) async {
      final app = await mountLeague(
        tester,
        Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => editLeague(c, 'tournament'),
              child: const Text('대회 만들기 테스트'),
            ),
          ),
        ),
      );
      await tap(tester, find.text('대회 만들기 테스트'));
      expect(find.textContaining('종료 일시:'), findsOneWidget);
      expect(find.byKey(const Key('league-end-date-time')), findsOneWidget);
      expect(find.text('운동 시간(분)'), findsNothing);
      await tester.enterText(find.byKey(const Key('league-name')), '겨울 테스트 대회');
      await tester.enterText(find.byKey(const Key('league-place')), '학교 코트');
      await tap(tester, find.byKey(const Key('league-save')));
      final created = app.league.list('tournaments').last;
      expect(created['endDate'], isA<String>());
      final savedEnd = DateTime.parse(created['endDate'] as String);
      final savedStart = DateTime.parse(created['start'] as String);
      expect(savedEnd.isBefore(savedStart), isFalse);
      expect(savedEnd.hour, savedStart.hour);
      expect(savedEnd.minute, savedStart.minute);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'demo ranking tournament exposes a separate demo approval action',
    (tester) async {
      final app = await mountLeague(
        tester,
        const LeagueScreen(kind: 'tournament', id: 'cup-soccer'),
      );
      await tap(tester, find.text('공인 심사 DEMO 승인'));
      await tap(tester, find.text('확인'));
      final tournament = app.league.list('tournaments').singleWhere(
        (t) => t['id'] == 'cup-soccer',
      );
      expect(tournament['certificationStatus'], 'approved');
      expect(tournament['demoCertification'], isTrue);
      expect(find.textContaining('실제 공인 심사 및 실제 회원'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('team panel creates persistent team using dialog validation', (
    tester,
  ) async {
    // 팀 만들기는 대회 허브가 아니라 랭킹·팀의 팀 패널로 옮겨졌다.
    final app = await mountLeague(
      tester,
      const Scaffold(body: TeamManagementPanel()),
    );
    await tap(tester, find.text('팀 만들기'));
    await tester.enterText(find.byKey(const Key('league-name')), '시연 신생팀');
    await tap(tester, find.byKey(const Key('league-save')));
    expect(app.league.list('teams').any((t) => t['name'] == '시연 신생팀'), isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('calendar exposes linked tournament without manual edit/delete', (
    tester,
  ) async {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day + 3);
    final app = await mountLeague(
      tester,
      Scaffold(
        body: SingleChildScrollView(child: WorkoutCalendar(initialDate: day)),
      ),
    );
    await app.league.participate('upcoming', true);
    await tester.pumpAndSettle();
    await keyTap(tester, 'calendar-schedule-toggle-label');
    await tap(tester, find.text('연결 상세'));
    expect(find.text('대회 상세'), findsOneWidget);
    expect(find.text('겨울 3대3 챌린지'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
