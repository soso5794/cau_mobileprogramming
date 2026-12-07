import 'dart:ui' show Tristate;

import 'package:exercise_assist/calendar/workout_calendar.dart';
import 'package:exercise_assist/calendar/workout_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

const _menuRoutes = {
  '러닝 기록': '/me/running-records',
  '주간 운동 계획': '/me/plan',
  '운동 기록·분석': '/me/analysis',
};

Finder _scroll(String page) => find
    .descendant(
      of: find.byKey(PageStorageKey('profile-$page-scroll')),
      matching: find.byType(Scrollable),
    )
    .first;

double _offset(WidgetTester tester, String page) =>
    tester.state<ScrollableState>(_scroll(page)).position.pixels;

void main() {
  testWidgets('monthly remaining count follows completion and undo', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.signUp(
      '캘린더 회원',
      'calendar-count@example.com',
      'test1234',
      true,
    );
    final now = DateTime.now();
    await app.members.save(
      app.members.profile!.copyWith(
        onboarding: 'deferred',
        events: [
          WorkoutEvent(
            id: 'basketball',
            title: '농구 경기',
            sport: '농구',
            start: DateTime(now.year, now.month, 1, 12),
            minutes: 60,
          ),
          WorkoutEvent(
            id: 'next-month',
            title: '다음 달 경기',
            sport: '농구',
            start: DateTime(now.year, now.month + 1, 1, 12),
            minutes: 60,
            completed: true,
          ),
        ],
      ),
    );
    await openApp(tester, app, location: '/me?tab=calendar');

    void expectCount(String label, String count) {
      final labelInCalendar = find.descendant(
        of: find.byType(WorkoutCalendar),
        matching: find.text(label),
      );
      final card = find
          .ancestor(of: labelInCalendar, matching: find.byType(Column))
          .first;
      expect(
        find.descendant(of: card, matching: find.text(count)),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(
              find.descendant(of: card, matching: find.byType(Text)),
            )
            .map((w) => w.data)
            .join(' / '),
      );
    }

    expectCount('이번 달 남은 일정', '1');
    expectCount('운동 완료', '0');
    await keyTap(tester, 'calendar-day-1');
    await keyTap(tester, 'calendar-schedule-toggle-label');
    await tap(tester, find.widgetWithText(FilterChip, '예정'));
    expectCount('이번 달 남은 일정', '0');
    expect(app.members.profile!.events.first.completed, isTrue);
    expect(
      find.text('${now.year}년 ${now.month}월  ·  0개 남음  ·  1개 완료'),
      findsOneWidget,
    );

    await tap(tester, find.widgetWithText(FilterChip, '운동 완료'));
    expectCount('이번 달 남은 일정', '1');
    expectCount('운동 완료', '0');
    expect(app.members.profile!.events.first.completed, isFalse);

    await keyTap(tester, 'calendar-next');
    expectCount('이번 달 남은 일정', '0');
    // Next month's completed event is counted only when that month is selected.
    expect(
      find.text(
        '${DateTime(now.year, now.month + 1).year}년 ${DateTime(now.year, now.month + 1).month}월  ·  0개 남음  ·  1개 완료',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar has integrated weather and three tools', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(tester, app, location: '/me');

    expect(find.byType(WorkoutCalendar), findsNothing);
    await tester.scrollUntilVisible(
      find.text('AI 운동 도우미'),
      250,
      scrollable: _scroll('info'),
    );
    for (final title in _menuRoutes.keys) {
      expect(find.text(title), findsNothing);
    }
    await keyTap(tester, 'profile-tab-calendar');
    expect(find.byType(WorkoutCalendar), findsOneWidget);
    expect(find.text('내 운동 캘린더'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('운동 기록·분석'),
      250,
      scrollable: _scroll('calendar'),
    );
    for (final title in _menuRoutes.keys) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('실시간 운동 날씨'), findsNothing);
    expect(find.byKey(const Key('calendar-weather-summary')), findsOneWidget);
    expect(find.byKey(const Key('weather-region-query')), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      4,
    );
    expect(tester.takeException(), isNull);
  });

  for (final page in ['info', 'calendar']) {
    testWidgets('bottom profile navigation scrolls $page to the top', (
      tester,
    ) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final router = await openApp(tester, app, location: '/me');
      if (page == 'calendar') {
        await keyTap(tester, 'profile-tab-calendar');
        await keyTap(tester, 'calendar-next');
      }
      final profileButton = find.widgetWithText(NavigationDestination, '내정보');

      // Reselecting the current destination scrolls the active inner tab.
      await tester.drag(_scroll(page), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(_offset(tester, page), greaterThan(0));
      final startOffset = _offset(tester, page);
      await tester.tap(profileButton);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(_offset(tester, page), greaterThan(0));
      expect(_offset(tester, page), lessThan(startOffset));
      await tester.pumpAndSettle();
      expect(_offset(tester, page), 0);

      // Returning through bottom navigation preserves the saved position.
      await tester.drag(_scroll(page), const Offset(0, -300));
      await tester.pumpAndSettle();
      final savedOffset = _offset(tester, page);
      await tap(tester, find.widgetWithText(NavigationDestination, '홈'));
      await tap(tester, profileButton);
      expect(_offset(tester, page), savedOffset);

      // A nested feature page returns to the profile root before scrolling.
      await tester.drag(_scroll(page), const Offset(0, -300));
      await tester.pumpAndSettle();
      router.go(page == 'info' ? '/me/ai' : '/me/plan');
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(NavigationDestination, '홈'));
      await tap(tester, profileButton);
      expect(
        router.routeInformationProvider.value.uri.path,
        page == 'info' ? '/me/ai' : '/me/plan',
      );
      await tap(tester, profileButton);
      expect(router.routeInformationProvider.value.uri.path, '/me');
      expect(_offset(tester, page), 0);
      if (page == 'calendar') {
        final nextMonth = DateTime(
          DateTime.now().year,
          DateTime.now().month + 1,
        );
        expect(
          find.text('${nextMonth.year}년 ${nextMonth.month}월'),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'date, month and separate scroll positions survive tabs and settings',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final router = await openApp(tester, app, location: '/me');

      await tester.drag(_scroll('info'), const Offset(0, -280));
      await tester.pumpAndSettle();
      final infoOffset = _offset(tester, 'info');
      await keyTap(tester, 'profile-tab-calendar');
      await keyTap(tester, 'calendar-next');
      await keyTap(tester, 'calendar-day-8');
      final now = DateTime.now();
      final nextMonth = DateTime(now.year, now.month + 1);
      expect(
        find.text('${nextMonth.year}년 ${nextMonth.month}월'),
        findsOneWidget,
      );
      final selection = find.byKey(const Key('calendar-day-8'));
      final cellSize = tester.getSize(selection);
      expect(cellSize.height, lessThan(cellSize.width));
      expect(cellSize.height, lessThanOrEqualTo(44));
      final gridWidth = tester
          .getSize(find.byKey(const Key('calendar-compact-grid')))
          .width;
      expect(gridWidth, closeTo(cellSize.width * 7 + 12, 0.5));
      final cell = tester.widget<InkWell>(selection);
      expect(cell.customBorder, const CircleBorder(eccentricity: 1.0));
      final decoration =
          tester
                  .widget<Container>(
                    find.byKey(const Key('calendar-day-shape-8')),
                  )
                  .decoration
              as ShapeDecoration;
      final shape = decoration.shape as CircleBorder;
      expect(shape.eccentricity, 1.0);
      // A genuine ellipse has no flat top edge, unlike a capsule.
      final path = shape.getOuterPath(Offset.zero & cellSize);
      expect(path.contains(cellSize.center(Offset.zero)), isTrue);
      expect(
        path.contains(Offset(cellSize.width * 0.25, cellSize.height * 0.02)),
        isFalse,
      );
      expect(
        tester
            .getSemantics(selection)
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      await tester.drag(_scroll('calendar'), const Offset(0, -220));
      await tester.pumpAndSettle();
      final calendarOffset = _offset(tester, 'calendar');

      await keyTap(tester, 'profile-tab-info');
      expect(_offset(tester, 'info'), closeTo(infoOffset, 1));
      await keyTap(tester, 'profile-tab-calendar');
      expect(_offset(tester, 'calendar'), closeTo(calendarOffset, 1));
      await tap(tester, find.byTooltip('설정'));
      router.pop();
      await tester.pumpAndSettle();
      expect(_offset(tester, 'calendar'), closeTo(calendarOffset, 1));
      await tester.drag(_scroll('calendar'), const Offset(0, 1500));
      await tester.pumpAndSettle();
      expect(
        find.text('${nextMonth.year}년 ${nextMonth.month}월'),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(selection)
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );

      router.go('/sports');
      await tester.pumpAndSettle();
      router.go('/me');
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutCalendar), findsOneWidget);
      expect(
        find.text('${nextMonth.year}년 ${nextMonth.month}월'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  for (final entry in _menuRoutes.entries) {
    testWidgets('${entry.key} returns to the calendar and its scroll position', (
      tester,
    ) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      final router = await openApp(tester, app, location: '/me');
      await keyTap(tester, 'profile-tab-calendar');
      await tap(tester, find.text(entry.key));
      expect(router.routeInformationProvider.value.uri.path, entry.value);
      // FeaturePage's explicit back button and the running page's existing back action.
      await tap(
        tester,
        find.byTooltip(entry.key == '러닝 기록' ? '내정보' : '뒤로').first,
      );
      expect(router.routeInformationProvider.value.uri.path, '/me');
      expect(find.byType(WorkoutCalendar), findsOneWidget);
      expect(find.text(entry.key).hitTestable(), findsOneWidget);
    });
  }

  testWidgets('account changes reset calendar selection and scroll state', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(tester, app, location: '/me');
    await keyTap(tester, 'profile-tab-calendar');
    await keyTap(tester, 'calendar-next');
    await app.members.useDemo('demo-soccer');
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutCalendar), findsNothing);
    await keyTap(tester, 'profile-tab-calendar');
    final now = DateTime.now();
    expect(find.text('${now.year}년 ${now.month}월'), findsOneWidget);
    expect(_offset(tester, 'calendar'), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'calendar stays usable with narrow, rotated, large-text light views',
    (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(tester, app, location: '/me', size: const Size(320, 844));
      await keyTap(tester, 'profile-tab-calendar');
      expect(
        find.byKey(const Key('calendar-next')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(844, 390);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('운동 기록·분석'),
        250,
        scrollable: _scroll('calendar'),
      );
      await tester.pumpAndSettle();
      expect(find.text('운동 기록·분석').hitTestable(), findsOneWidget);
      expect(
        find.byKey(const Key('profile-tab-calendar')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
