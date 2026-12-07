import 'package:exercise_assist/calendar/workout_event.dart';
import 'package:exercise_assist/community/community_data.dart';
import 'package:exercise_assist/community/recruitment_card.dart';
import 'package:exercise_assist/design/photo_cards.dart';
import 'package:exercise_assist/models/app_state.dart';
import 'package:exercise_assist/screens/home_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/member_test_support.dart';
import 'support/l10n_finders.dart';

Future<AppState> basketballApp() async {
  final app = makeApp();
  await app.members.initialize();
  await app.members.useDemo('demo-basketball');
  return app;
}

void main() {
  test(
    'recommendation respects interests and favorites without unrelated fallback',
    () {
      expect(recommendedRecruitments([], {}).isEmpty, isTrue);
      expect(recommendedRecruitments(['등산'], {}).isEmpty, isTrue);
      final posts = recommendedRecruitments(['농구', '런닝'], {'런닝'});
      expect(posts.length, 3);
      expect(posts.first.sport, '런닝');
      expect(posts.any((p) => p.sport == '축구'), isFalse);
    },
  );
  test('schedule includes ongoing/future only, sorted and capped at two', () {
    final now = DateTime(2026, 11, 25, 12);
    WorkoutEvent event(String id, int hour, {bool completed = false}) =>
        WorkoutEvent(
          id: id,
          title: id,
          sport: '농구',
          start: now.add(Duration(hours: hour)),
          minutes: 90,
          completed: completed,
        );
    expect(
      upcomingEvents([
        event('later', 3),
        event('past', -3),
        event('done', 1, completed: true),
        event('soon', 1),
        event('ongoing', -1),
      ], now).map((e) => e.id),
      ['ongoing', 'soon'],
    );
  });
  testWidgets(
    'home banner opens AI matching and sport filters in place',
    (tester) async {
      final app = await basketballApp();
      final router = await openApp(tester, app, size: const Size(450, 950));
      expect(find.byType(HomeDashboardScreen), findsOneWidget);
      expect(find.byKey(const Key('home-qr-attendance')), findsOneWidget);
      final tilePhoto = tester.widget<SportPhoto>(find.descendant(
        of: find.byKey(const Key('home-sport-농구')),
        matching: find.byType(SportPhoto),
      ));
      expect(tilePhoto.variant, SportPhotoVariant.homeTile);
      await keyTap(tester, 'home-community');
      expect(router.routeInformationProvider.value.uri.path, '/community');
      for (final sport in ['농구','런닝','축구']) {
        expect(find.byKey(Key('community-sport-$sport')), findsOneWidget);
      }
      expect(find.byKey(const Key('community-edit-interests')), findsNothing);
      await keyTap(tester, 'community-sport-농구');
      expect(router.routeInformationProvider.value.uri.path, '/community');
      await keyTap(tester, 'recruitment-basketball-3v3');
      expect(find.byType(RecruitmentDetailScreen), findsOneWidget);
      final detailPhotos = tester.widgetList<SportPhoto>(find.descendant(
        of: find.byType(RecruitmentDetailScreen),
        matching: find.byType(SportPhoto),
      ));
      expect(detailPhotos.any((p) => p.variant == SportPhotoVariant.recruitment), isTrue);
      expect(find.text('농구화 · 물 · 개인 수건'), findsOneWidget);
      await tapBack(tester);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/community');
    },
  );
  testWidgets(
    'home uses actual saved schedule and recommendation detail returns home',
    (tester) async {
      final app = await basketballApp();
      final event = WorkoutEvent(
        id: 'next',
        title: '내가 저장한 연습',
        sport: '농구',
        start: DateTime.now().add(const Duration(days: 1)),
        minutes: 60,
        place: '학교 코트',
        notes: '농구공 가져오기',
      );
      await app.members.save(app.members.profile!.copyWith(events: [event]));
      final router = await openApp(tester, app);
      await keyTap(tester, 'home-event-next');
      expect(find.text('농구공 가져오기'), findsOneWidget);
      Navigator.of(tester.element(find.text('농구공 가져오기'))).pop();
      await tester.pumpAndSettle();
      await keyTap(tester, 'recruitment-basketball-3v3');
      expect(find.byType(RecruitmentDetailScreen), findsOneWidget);
      await tapBack(tester);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/sports');
      expect(find.byType(HomeDashboardScreen), findsOneWidget);
    },
  );
  testWidgets(
    'recruitment detail shows a photo header and one info card row per field',
    (tester) async {
      final app = await basketballApp();
      final router = await openApp(tester, app);
      router.go('/community/posts/basketball-3v3');
      await tester.pumpAndSettle();
      expect(find.byType(RecruitmentDetailScreen), findsOneWidget);
      for (final label in ['일시', '장소', '인원', '모집 조건', '소개', '준비물']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('농구화 · 물 · 개인 수건'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('home sport order is fixed even for a running-only profile', (tester) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-running');
    await openApp(tester, app, size: const Size(600, 950));
    final basketball = tester.getTopLeft(find.byKey(const Key('home-sport-농구'))).dx;
    final running = tester.getTopLeft(find.byKey(const Key('home-sport-런닝'))).dx;
    final soccer = tester.getTopLeft(find.byKey(const Key('home-sport-축구'))).dx;
    expect(basketball, lessThan(running));
    expect(running, lessThan(soccer));
    expect(app.members.profile!.sports, ['런닝']);
    expect(app.members.profile!.favorites, {'런닝'});
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'home photo tiles open that sport community; court band opens the map',
    (tester) async {
      final app = await basketballApp();
      final router = await openApp(tester, app);
      // 관심 종목(농구)이 첫 번째 타일
      expect(
        tester.getTopLeft(find.byKey(const Key('home-sport-농구'))).dx,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('home-sport-축구'))).dx,
        ),
      );
      await keyTap(tester, 'home-sport-축구');
      expect(
        router.routeInformationProvider.value.uri.path,
        '/community/soccer',
      );
      router.go('/sports'); // 홈으로 돌아오기
      await tester.pumpAndSettle();
      await keyTap(tester, 'home-find-courts');
      expect(router.routeInformationProvider.value.uri.path, '/map');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('ranking cycles and can pause; old match link opens community', (
    tester,
  ) async {
    final app = await basketballApp();
    final router = await openApp(tester, app);
    expect(find.text('민트러너'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('코트러너'), findsOneWidget);
    await tap(tester, find.byTooltip('랭킹 자동 전환 일시정지'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('코트러너'), findsOneWidget);
    router.go('/match');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/community');
    expect(find.text('모임 찾기'), findsOneWidget);
  });
  testWidgets(
    'account switches reset explicit discovery filters',
    (tester) async {
      final app = await basketballApp();
      final router = await openApp(tester, app, location: '/community', size: const Size(450,950));
      await keyTap(tester,'community-sport-농구');
      expect(find.byKey(const Key('match-reset')), findsOneWidget);
      await app.members.logout();
      await tester.pumpAndSettle();
      await app.members.signUp('새계정','fresh-community@example.com','test1234',true);
      await app.members.save(app.members.profile!.copyWith(onboarding:'deferred'));
      router.go('/community');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('match-reset')), findsNothing);
      expect(find.byKey(const Key('community-sport-축구')), findsOneWidget);
    },
  );
  for (final path in [
    '/sports',
    '/community',
    '/community/basketball',
    '/community/posts/basketball-3v3',
  ]) {
    for (final width in [320.0, 1100.0]) {
      testWidgets('responsive light layout $path at $width with large text', (
        tester,
      ) async {
        final app = await basketballApp();

        await openApp(
          tester,
          app,
          location: path,
          size: Size(width, 850),
          scale: 2,
        );
        expect(tester.takeException(), isNull);
        final scrollable = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .hitTestable()
            .first;
        for (var i = 0; i < 5; i++) {
          await tester.drag(scrollable, const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
