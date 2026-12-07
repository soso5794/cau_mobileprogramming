import 'package:exercise_assist/community/sport_photo_strip.dart';
import 'package:exercise_assist/members/member_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/member_test_support.dart';

const groupPages = 'match-find-posts-pages';
const matePages = 'mate-recommendations-pages';

class CountingStore extends MemoryMemberStore {
  int reads = 0;
  int writes = 0;
  @override
  Future<String?> read() {
    reads++;
    return super.read();
  }

  @override
  Future<void> write(String value) {
    writes++;
    return super.write(value);
  }
}

double page(WidgetTester tester, String key) =>
    tester.widget<PageView>(find.byKey(Key(key))).controller!.page!;

Future<void> swipe(WidgetTester tester, String key, {bool next = true}) async {
  final area = tester.getRect(find.byKey(Key(key)));
  // Swipe below the nested sport/date strips, above the bottom navigation.
  await tester.dragFrom(
    Offset(area.center.dx, area.bottom - 110),
    Offset((next ? -1 : 1) * area.width * .85, 0),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('both categories swipe independently without store operations', (
    tester,
  ) async {
    final store = CountingStore();
    final app = makeApp(store: store);
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(tester, app, location: '/community');
    final reads = store.reads;
    final writes = store.writes;
    final fab = find.byKey(const Key('recruitment-create'));
    final fabPosition = tester.getRect(fab);
    await swipe(tester, groupPages);
    expect(page(tester, groupPages), 1);
    expect(find.text('내가 만든 모집글').hitTestable(), findsOneWidget);
    expect(tester.getRect(fab), fabPosition);
    await swipe(tester, groupPages);
    expect(page(tester, groupPages), 1);
    await keyTap(tester, 'community-category-mates');
    expect(page(tester, matePages), 0);
    expect(fab, findsNothing);
    await swipe(tester, matePages);
    expect(page(tester, matePages), 1);
    expect(find.text('함께 인증한 메이트가 아직 없어요.'), findsOneWidget);
    await swipe(tester, matePages);
    expect(page(tester, matePages), 1);
    await keyTap(tester, 'community-category-groups');
    expect(page(tester, groupPages), 1);
    await swipe(tester, groupPages, next: false);
    expect(page(tester, groupPages), 0);
    await swipe(tester, groupPages, next: false);
    expect(page(tester, groupPages), 0);
    await keyTap(tester, 'community-category-mates');
    expect(page(tester, matePages), 1);
    await swipe(tester, matePages, next: false);
    expect(page(tester, matePages), 0);
    expect(store.reads, reads);
    expect(store.writes, writes);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'horizontal strips keep their gestures and filters survive paging',
    (tester) async {
      final app = makeApp();
      await app.members.initialize();
      await app.members.useDemo('demo-basketball');
      await openApp(
        tester,
        app,
        location: '/community',
        size: const Size(320, 844),
      );
      final strip = find.byWidgetPredicate(
        (w) => w is SportPhotoStrip && w.keyPrefix == 'community-sport',
      );
      final horizontal = find.descendant(
        of: strip,
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        ),
      );
      await tester.drag(strip, const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(horizontal).position.pixels,
        greaterThan(0),
      );
      expect(page(tester, groupPages), 0);
      await tester.drag(strip, const Offset(800, 0));
      await tester.pumpAndSettle();
      await keyTap(tester, 'community-sport-농구');
      final dateList = find.byKey(const Key('community-date-strip'));
      await tester.drag(dateList, const Offset(-170, 0));
      await tester.pumpAndSettle();
      expect(page(tester, groupPages), 0);
      await tester.drag(dateList, const Offset(900, 0));
      await tester.pumpAndSettle();
      final now = DateTime.now();
      final dateKey = 'match-date-${now.year}-${now.month}-${now.day}';
      await keyTap(tester, dateKey);
      await keyTap(tester, 'match-filter-toggle');
      await tap(tester, find.widgetWithText(InputChip, '지역'));
      await tester.enterText(find.byType(TextFormField), '검색결과없음');
      await tap(tester, find.text('적용'));
      await swipe(tester, groupPages);
      await swipe(tester, groupPages, next: false);
      expect(page(tester, groupPages), 0);
      expect(find.text('지역: 검색결과없음'), findsOneWidget);
      await tester.drag(
        find.byKey(const PageStorageKey('find-groups-list')),
        const Offset(0, 2000),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SportPhotoStrip>(strip).selected, '농구');
      expect(
        find.textContaining('${now.year}년 ${now.month}월 ${now.day}일 선택됨'),
        findsOneWidget,
      );
      await keyTap(tester, 'community-category-mates');
      await keyTap(tester, 'mate-sport-런닝');
      await swipe(tester, matePages);
      await swipe(tester, matePages, next: false);
      final mateStrip = find.byWidgetPredicate(
        (w) => w is SportPhotoStrip && w.keyPrefix == 'mate-sport',
      );
      expect(tester.widget<SportPhotoStrip>(mateStrip).selected, '런닝');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('standalone mate route supports swipes and button selection', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(tester, app, location: '/community/mates');
    await swipe(tester, matePages);
    expect(page(tester, matePages), 1);
    await keyTap(tester, 'mate-recommendations');
    expect(page(tester, matePages), 0);
    await keyTap(tester, 'mate-history');
    expect(page(tester, matePages), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow large text pages keep selection across rotation', (
    tester,
  ) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(
      tester,
      app,
      location: '/community',
      size: const Size(320, 740),
      scale: 2,
    );
    await swipe(tester, groupPages);
    expect(page(tester, groupPages), 1);
    tester.view.physicalSize = const Size(740, 320);
    await tester.pumpAndSettle();
    expect(page(tester, groupPages), 1);
    await swipe(tester, groupPages, next: false);
    expect(page(tester, groupPages), 0);
    tester.view.physicalSize = const Size(320, 740);
    await tester.pumpAndSettle();
    await keyTap(tester, 'community-category-mates');
    await swipe(tester, matePages);
    expect(page(tester, matePages), 1);
    tester.view.physicalSize = const Size(740, 320);
    await tester.pumpAndSettle();
    expect(page(tester, matePages), 1);
    expect(tester.takeException(), isNull);
  });
}
