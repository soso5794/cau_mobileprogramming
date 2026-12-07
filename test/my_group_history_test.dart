import 'package:exercise_assist/community/community_data.dart';
import 'package:exercise_assist/community/my_group_history.dart';
import 'package:exercise_assist/features/workout_qr_session.dart';
import 'package:exercise_assist/members/member_models.dart';
import 'package:exercise_assist/recruitment/recruitment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/member_test_support.dart';
import 'support/l10n_finders.dart';

void main() {
  final now = DateTime(2026, 12, 4, 12);
  RecruitmentPreview post(String id, DateTime end, {String owner = 'me', List<String> attendees = const [], bool merged = false}) => RecruitmentPreview(
    id: id, sport: '농구', title: id, time: '일시', place: '코트', condition: '보통', people: '1/6', description: '설명', equipment: '물', isDemo: false, authorId: owner, participantIds: attendees, merged: merged,
    recruitmentInput: RecruitmentInput(sport: '농구', start: end.subtract(const Duration(hours: 1)), end: end, place: '코트', minPeople: 2, maxPeople: 6, intensity: '보통', fields: const {}, details: '', allowMerge: true),
  );
  WorkoutQrSession session(String id, DateTime at, List<String> attendees) => WorkoutQrSession(id: id, sport: '농구', teamName: '우리 팀', opponentName: '상대 팀', place: '코트', hostId: 'me', matchAt: at, issuedAt: at, attendeeIds: attendees);
  test('upcoming groups separate author and attendee and retain merged groups', () {
    final end = now.add(const Duration(days: 1));
    final posts = [post('mine', end, attendees: ['me']), post('joined', end, owner: 'other', attendees: ['me'], merged: true), post('unrelated', end, owner: 'other'), post('ended', now)];
    expect(MyGroupHistory.upcoming(posts, 'me', now, own: true).map((p) => p.id), ['mine']);
    expect(MyGroupHistory.upcoming(posts, 'me', now, own: false).map((p) => p.id), ['joined']);
    expect(MyGroupHistory.pastApplications(posts, 'me', now).map((p) => p.id), ['ended']);
  });
  test('30 day expiry is a view filter with an exclusive cutoff', () {
    final old = now.subtract(const Duration(days: 30));
    expect(MyGroupHistory.recent(old, now), isFalse);
    expect(MyGroupHistory.recent(old.add(const Duration(seconds: 1)), now), isTrue);
    expect(MyGroupHistory.recent(now, now), isTrue);
    expect(MyGroupHistory.recent(now.add(const Duration(seconds: 1)), now), isFalse);
    final posts = [post('old', old), post('recent', old.add(const Duration(seconds: 1)))];
    expect(MyGroupHistory.pastApplications(posts, 'me', now).map((p) => p.id), ['recent']);
    expect(posts.length, 2);
  });
  test('QR history and mates exclude unverified, old and duplicate attendees', () {
    final me = MemberProfile(id: 'me', email: '', nickname: '나', verifiedSessionIds: {'ok', 'old'}, tierExperiencePoints: 50);
    final sessions = [session('ok', now, ['me', 'mate', 'mate', WorkoutQrSession.accountFingerprint('me')]), session('old', now.subtract(const Duration(days: 30)), ['me', 'oldMate']), session('issued-only', now, [])];
    final visible = MyGroupHistory.verified(sessions, me, now);
    expect(visible.map((s) => s.id), ['ok']);
    expect(MyGroupHistory.mates(visible, me.id).keys, ['mate']);
    expect(MyGroupHistory.mates(visible, me.id)['mate']!.length, 1);
    expect(me.tierExperiencePoints, 50);
    expect(me.verifiedSessionIds, {'ok', 'old'});
  });
  testWidgets('both tabs keep circular create button and separate history entry', (tester) async {
    final app = makeApp();
    await app.members.initialize();
    await app.members.useDemo('demo-basketball');
    await openApp(tester, app, location: '/community', size: const Size(450, 950));
    final allDates = find.byKey(const Key('match-all-dates'));
    expect(tester.getSize(allDates), const Size(48, 48));
    final groupSportSize = tester.getSize(find.byKey(const Key('community-sport-농구')));
    final fab = find.byKey(const Key('recruitment-create'));
    expect(fab, findsOneWidget);
    expect(tester.widget<FloatingActionButton>(fab).shape, isA<CircleBorder>());
    final before = tester.getCenter(fab);
    await keyTap(tester, 'match-my-posts');
    expect(fab, findsOneWidget);
    expect(tester.getCenter(fab), before);
    expect(find.text('내가 만든 모집글'), findsOneWidget);
    expect(find.text('내가 참여한 모집글'), findsOneWidget);
    await keyTap(tester, 'my-workout-history');
    expect(find.text('QR 인증 완료 운동'), findsOneWidget);
    expect(find.text('지난 모집 신청 내역'), findsOneWidget);
    await tapBack(tester);
    await tester.pumpAndSettle();
    await keyTap(tester, 'community-category-mates');
    expect(fab, findsNothing);
    expect(find.byKey(const Key('mate-sport-농구')), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('mate-sport-농구'))), groupSportSize);
    expect(find.byKey(const Key('mate-sport-런닝')), findsOneWidget);
    expect(find.byKey(const Key('mate-sport-축구')), findsNothing);
    await keyTap(tester, 'mate-sport-런닝');
    expect(find.byKey(const Key('mate-sport-런닝')), findsOneWidget);
    await keyTap(tester, 'mate-history');
    expect(find.text('함께 인증한 메이트가 아직 없어요.'), findsOneWidget);
    await keyTap(tester, 'community-category-groups');
    expect(fab, findsOneWidget);
    expect(find.text('내가 만든 모집글'), findsOneWidget);
    await keyTap(tester, 'community-category-mates');
    expect(find.text('함께 인증한 메이트가 아직 없어요.'), findsOneWidget);
  });
}
