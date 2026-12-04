import 'email_verification.dart';
import '../group_merge/merge_model.dart';
import 'package:flutter/foundation.dart';

import 'member_models.dart';
import '../admin/operations_data.dart';
import '../community/community_data.dart';
import '../recruitment/recruitment.dart';
import 'member_repository.dart';
import '../calendar/workout_event.dart';
import '../ranking/ranking_data.dart';
import '../features/workout_qr_session.dart';

class MemberController extends ChangeNotifier {
  MemberController(this.repository);
  final MemberRepository repository;
  bool get emailVerified => repository.emailVerified;
  Future<EmailChallenge?> requestEmailVerification(
    String email, {
    bool forSignup = false,
  }) async {
    EmailChallenge? challenge;
    final ok = await _run(() async {
      challenge = await repository.requestEmailVerification(
        email,
        forSignup: forSignup,
      );
    });
    return ok ? challenge : null;
  }

  Future<bool> confirmEmailVerification(EmailProof proof) =>
      _run(() => repository.confirmEmailVerification(proof));
  bool get sharedMode => repository.sharedMode;
  Future<bool> refresh() => _run(repository.refresh);
  Future<bool> migrateLocalAccount(
    String email,
    String password, {
    EmailProof? emailProof,
  }) => _run(
    () =>
        repository.migrateLocalAccount(email, password, emailProof: emailProof),
  );
  Future<bool> importLocalOperations() =>
      _run(repository.importLocalOperations);
  MemberProfile? get profile => repository.current;
  bool get isOperator => repository.isOperator;
  List<MemberProfile> get managedMembers => repository.managedMembers;
  List<MemberProfile> get matchingProfiles => repository.matchingProfiles;
  OperationsData get operations => repository.operations;
  Future<bool> loginOperator(String password) =>
      _run(() => repository.loginOperator(password));
  Future<bool> saveManagedProfile(MemberProfile p) =>
      _run(() => repository.saveManagedProfile(p));
  Future<bool> saveManagedEvent(String owner, WorkoutEvent e) =>
      _run(() => repository.saveManagedEvent(owner, e));
  Future<bool> deleteManagedEvent(String owner, String id) =>
      _run(() => repository.deleteManagedEvent(owner, id));
  Future<bool> saveRanking(RankingEntry e) =>
      _run(() => repository.saveRanking(e));
  Future<bool> deleteRanking(String id) =>
      _run(() => repository.deleteRanking(id));
  Future<bool> refreshRankings() => _run(repository.refreshRankings);
  Future<bool> saveSportRanking(SportRankingEntry e) =>
      _run(() => repository.saveSportRanking(e));
  Future<bool> deleteSportRanking(String id) =>
      _run(() => repository.deleteSportRanking(id));
  Future<bool> publishRecruitment(
    RecruitmentInput input,
    RecruitmentDraft draft, {
    required String ownerId,
  }) =>
      _run(() => repository.publishRecruitment(input, draft, ownerId: ownerId));
  Future<bool> saveRecruitment(RecruitmentPreview p) =>
      _run(() => repository.saveRecruitment(p));
  Future<bool> deleteRecruitment(String id) =>
      _run(() => repository.deleteRecruitment(id));
  Future<bool> createWorkoutQrSession(WorkoutQrSession session) =>
      _run(() => repository.createWorkoutQrSession(session));
  Future<bool> confirmWorkoutQrSession(WorkoutQrSession session) =>
      _run(() => repository.confirmWorkoutQrSession(session));
  Future<bool> simulateDemoQrAttendance(WorkoutQrSession session) =>
      _run(() => repository.simulateDemoQrAttendance(session));
  Future<bool> deleteOwnRecruitment(String id) =>
      _run(() => repository.deleteOwnRecruitment(id));
  Future<bool> changeParticipation(String id, bool join) =>
      _run(() => repository.changeParticipation(id, join));
  Future<bool> requestMerge(MergeCandidate candidate, String terms) =>
      _run(() => repository.requestMerge(candidate, terms));
  Future<bool> requestMate(String recipientId, String sport, String message) =>
      _run(() => repository.requestMate(recipientId, sport, message));
  Future<bool> respondMate(
    String requestId,
    String action, {
    DateTime? scheduledAt,
    String? place,
    int minutes = 60,
  }) => _run(() => repository.respondMate(
    requestId,
    action,
    scheduledAt: scheduledAt,
    place: place,
    minutes: minutes,
  ));
  Future<bool> respondMerge(
    String id,
    int revision,
    String action, {
    String? terms,
  }) => _run(() => repository.respondMerge(id, revision, action, terms: terms));
  bool ready = false, busy = false, _disposed = false;
  String? error, errorField;
  Future<bool> _run(Future<void> Function() action) async {
    if (busy || _disposed) return false;
    busy = true;
    error = null;
    errorField = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on MemberFailure catch (e) {
      error = e.message;
      errorField = e.field;
      return false;
    } catch (_) {
      error = '기기 저장소를 읽거나 저장하지 못했어요. 다시 시도해주세요.';
      return false;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> initialize() => _run(() async {
    await repository.restore();
    ready = true;
  });
  Future<bool> checkSignupAvailability(String email, String nickname) =>
      _run(() => repository.checkSignupAvailability(email, nickname));

  void clearError() {
    if (error == null && errorField == null) return;
    error = null;
    errorField = null;
    if (!_disposed) notifyListeners();
  }

  Future<bool> signUp(
    String name,
    String email,
    String password,
    bool agreed, {
    EmailProof? emailProof,
  }) => _run(
    () => repository.signUp(
      name,
      email,
      password,
      agreed,
      emailProof: emailProof,
    ),
  );
  Future<bool> login(String email, String password, bool remember) =>
      _run(() => repository.login(email, password, remember));
  Future<bool> useDemo(String id) => _run(() => repository.useDemo(id));
  Future<bool> save(MemberProfile p) => _run(() => repository.save(p));
  Future<String?> requestPasswordReset(String email) async {
    String? challenge;
    final ok = await _run(() async {
      challenge = await repository.requestPasswordReset(email);
    });
    return ok ? challenge : null;
  }

  Future<bool> resetPassword(
    String email,
    String challengeId,
    String code,
    String password,
  ) => _run(() => repository.resetPassword(email, challengeId, code, password));
  Future<bool> logout() => _run(repository.logout);
  Future<bool> toggleFavorite(String sport) async {
    final p = profile;
    if (p == null) return false;
    final next = {...p.favorites};
    if (!next.add(sport)) next.remove(sport);
    return save(p.copyWith(favorites: next));
  }

  Future<bool> cancelApplication(String id) async {
    final p = profile;
    if (p == null || !p.isDemo) return false;
    return save(
      p.copyWith(cancelledApplications: {...p.cancelledApplications, id}),
    );
  }

  Future<bool> saveEvent(WorkoutEvent event, {required String ownerId}) =>
      _run(() async {
        final p = profile;
        if (p == null || p.id != ownerId) {
          throw const MemberFailure('계정이 바뀌었어요. 캘린더를 다시 열어주세요.');
        }
        final problem = event.validate();
        if (problem != null) throw MemberFailure(problem);
        final events = [...p.events.where((e) => e.id != event.id), event]
          ..sort((a, b) => a.start.compareTo(b.start));
        await repository.save(p.copyWith(events: events));
      });
  Future<bool> deleteEvent(String id, {required String ownerId}) =>
      _run(() async {
        final p = profile;
        if (p == null || p.id != ownerId) {
          throw const MemberFailure('계정이 바뀌었어요. 캘린더를 다시 열어주세요.');
        }
        if (p.events.any((e) => e.id == id && e.isRecruitment)) {
          throw const MemberFailure('모집에 연결된 일정은 모집 상세에서 참가 취소·삭제해주세요.');
        }
        await repository.save(
          p.copyWith(events: p.events.where((e) => e.id != id).toList()),
        );
      });

  @override
  void dispose() {
    _disposed = true;
    repository.passwordReset.close();
    repository.adminGateway.close();
    super.dispose();
  }
}
