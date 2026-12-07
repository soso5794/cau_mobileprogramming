import 'package:exercise_assist/l10n/app_localizations.dart';
import 'dart:convert';

import '../league/league_screens.dart';

import 'package:flutter/material.dart';

import '../ai/ai_gateway.dart';
import '../ai/ai_settings.dart';
import '../community/my_group_history.dart';
import '../community/community_navigation.dart';
import '../design/app_bar_scroll_view.dart';
import '../community/sport_photo_strip.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../members/member_models.dart';
import '../models/app_state.dart';
import '../models/sport_icons.dart';
import 'mate_matcher.dart';
import 'workout_tier.dart';
import '../routing/app_routes.dart';

class MateMatchingScreen extends StatefulWidget {
  const MateMatchingScreen({
    super.key,
    this.embedded = false,
    this.active = true,
    this.header,
  });

  final bool embedded;
  final bool active;
  final Widget? header;

  @override
  State<MateMatchingScreen> createState() => _MateMatchingScreenState();
}

class _MateMatchingScreenState extends State<MateMatchingScreen> {
  String? _sport;
  bool _aiAnalyzing = false;
  String? _aiSummary;
  // Language the summary was written in; hidden after switching languages.
  String? _aiSummaryLanguage;
  String? _aiError;
  int _analysisGeneration = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.members.profile;
    if (profile == null) return const SizedBox.shrink();
    final sports = profile.sports.toSet().toList();
    final selected = sports.contains(_sport)
        ? _sport!
        : (sports.isEmpty ? '' : sports.first);
    final suggestions = selected.isEmpty
        ? const <_MateSuggestion>[]
        : _buildSuggestions(profile, app.members.matchingProfiles, selected);
    final scheme = Theme.of(context).colorScheme;

    final content = CommunitySubtabPager(
      key: ValueKey(profile.id),
      labels: const ['메이트 추천', '함께한 메이트'],
      keys: const ['mate-recommendations', 'mate-history'],
      active: widget.active,
      leading: widget.header,
      children: [
        AppBarScrollView(
          key: const PageStorageKey('mate-recommendations-list'),
          primary: true,
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            AppText(
              '나와 잘 맞는 운동 메이트',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            AppText(
              '모집글이 아닌 실제 회원 프로필을 비교해 나와 잘 맞는 운동 상대를 추천해요.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (sports.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.sports_outlined, size: 40),
                      const SizedBox(height: 8),
                      const AppText('먼저 관심 운동을 등록해주세요.'),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () => context.push(AppRoutes.editProfile),
                        child: const AppText('운동 프로필 설정'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              AppText(
                '내 관심 종목',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              SportPhotoStrip(
                sports: sports,
                selected: selected,
                keyPrefix: 'mate-sport',
                compact: true,
                onSelected: (sport) {
                  if (sport == selected) return;
                  setState(() {
                    _sport = sport;
                    _analysisGeneration++;
                    _aiAnalyzing = false;
                    _aiSummary = null;
                    _aiError = null;
                  });
                },
              ),
              const SizedBox(height: 8),
              _MyMatchCriteria(profile: profile, sport: selected),
              if (app.usesLocalAi) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.tertiaryContainer.withAlpha(90),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const AppText(
                    '이 앱 빌드에 OpenRouter 키가 없어 기본 매칭 점수만 계산하고 있어요. DeepSeek AI 분석은 키를 포함해 빌드하면 사용할 수 있어요.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('ai-mate-match-analyze'),
                onPressed:
                    _aiAnalyzing || suggestions.isEmpty || app.usesLocalAi
                    ? null
                    : () =>
                          _analyzeMatches(app, profile, selected, suggestions),
                icon: _aiAnalyzing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                label: AppText(
                  _aiAnalyzing
                      ? 'AI가 메이트를 분석하고 있어요...'
                      : (app.usesLocalAi
                            ? 'AI 키가 포함된 앱에서 분석 가능'
                            : 'AI로 메이트 추천 분석'),
                ),
              ),
              if (_aiError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: AppText(
                    _aiError!,
                    style: TextStyle(color: scheme.error, fontSize: 12),
                  ),
                ),
              if (_aiSummary != null &&
                  _aiSummaryLanguage ==
                      AppLocalizations.of(context).locale.languageCode)
                Card(
                  color: scheme.primaryContainer.withAlpha(100),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppText(
                          'AI 매칭 분석',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 5),
                        AppText(_aiSummary!, style: const TextStyle(height: 1.4)),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppText(
                      '추천 결과',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  AppText(
                    '${suggestions.length}명',
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (suggestions.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: AppText(
                      '조건에 맞는 다른 회원이 아직 없어요. 관심 종목이나 운동 프로필을 확인해 주세요.',
                    ),
                  ),
                ),
              for (final suggestion in suggestions)
                _SuggestionCard(
                  suggestion: suggestion,
                  onOpenMember: () =>
                      _showMemberDetails(context, suggestion.member, selected),
                ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withAlpha(100),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const AppText(
                '추천 대상은 모집글이 아닌 다른 회원의 공개 운동 프로필입니다. 기본 적합도 점수는 앱이 계산하고, AI 분석은 상위 회원의 특징과 공통점, 함께할 운동을 설명합니다. 이메일·계정 ID는 AI에 전송하지 않아요.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        AppBarScrollView(
          key: const PageStorageKey('mate-history-list'),
          primary: true,
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: const [RecentWorkoutMates()],
        ),
      ],
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: const AppText('운동 메이트')),
      body: content,
    );
  }

  Future<void> _analyzeMatches(
    AppState app,
    MemberProfile profile,
    String sport,
    List<_MateSuggestion> suggestions,
  ) async {
    if (_aiAnalyzing) return;
    final generation = ++_analysisGeneration;
    final isEnglish =
        AppLocalizations.of(context).locale.languageCode == 'en';
    final replyLanguage = isEnglish
        ? AiReplyLanguage.english
        : AiReplyLanguage.korean;
    setState(() {
      _aiAnalyzing = true;
      _aiSummary = null;
      _aiError = null;
    });

    String compact(String? value, {int max = 48}) {
      var text = (value ?? '').trim();
      if (text.isEmpty) return isEnglish ? 'Not specified' : '미설정';
      if (isEnglish) {
        // English mode sends English data (nicknames included) so no Korean
        // reaches the answer; unknown values are left for the model to translate.
        text = context.tr(text);
        max += 16;
      }
      return text.length <= max ? text : '${text.substring(0, max)}…';
    }

    String sportName(String value) {
      if (!isEnglish) return value;
      return switch (value) {
        '농구' => 'Basketball',
        '런닝' => 'Running',
        '축구' => 'Soccer',
        '요트' => 'Sailing',
        '등산' => 'Hiking',
        '카약' => 'Kayaking',
        '자전거' => 'Cycling',
        _ => value,
      };
    }

    String field(String korean, String english) =>
        isEnglish ? english : korean;

    final myAnswers = profile.answers[sport] ?? const <String, String>{};
    final isRunning = sport == '런닝';
    final myProfile = <String, String>{
      field('지역', 'Region'): compact(profile.common['region'], max: 24),
      field('가능 시간', 'Available times'): compact(
        profile.common['times'],
        max: 24,
      ),
      field('운동 목적', 'Workout goal'): compact(
        profile.common['purposes'] ?? profile.common['purpose'],
        max: 32,
      ),
      field('실력/페이스', 'Skill / pace'): compact(
        isRunning ? myAnswers['pace'] : myAnswers['skill'],
        max: 20,
      ),
      field('포지션/목표 거리', 'Position / target distance'): compact(
        isRunning ? myAnswers['distance'] : myAnswers['positions'],
        max: 20,
      ),
      field('주간 빈도', 'Weekly frequency'): compact(
        myAnswers['frequency'],
        max: 16,
      ),
    };

    // Only the two highest-ranked results are sent. Public profile fields only;
    // account IDs, email addresses, XP totals and other private fields are excluded.
    // AI 분석에는 상위 회원 프로필만 전달한다. 모집글은 후보에 포함하지 않는다.
    final candidates = suggestions.take(2).map((item) {
      final member = item.member;
      final answers = member.answers[sport] ?? const <String, String>{};
      return <String, String>{
        field('구분', 'Type'): isEnglish ? 'Member' : '회원',
        field('닉네임', 'Nickname'): compact(member.nickname, max: 16),
        field('지역', 'Region'): compact(member.common['region'], max: 24),
        field('가능 시간', 'Available times'): compact(
          member.common['times'],
          max: 24,
        ),
        field('운동 목적', 'Workout goal'): compact(
          member.common['purposes'] ?? member.common['purpose'],
          max: 32,
        ),
        field('실력/페이스', 'Skill / pace'): compact(
          isRunning ? answers['pace'] : answers['skill'],
          max: 20,
        ),
        field('포지션/목표 거리', 'Position / target distance'): compact(
          isRunning ? answers['distance'] : answers['positions'],
          max: 20,
        ),
        field('주간 빈도', 'Weekly frequency'): compact(
          answers['frequency'],
          max: 16,
        ),
        field('자기소개', 'Introduction'): compact(
          member.common['bio'],
          max: 64,
        ),
      };
    }).toList();

    final payload = jsonEncode({
      field('종목', 'Sport'): sportName(sport),
      field('내 프로필', 'My profile'): myProfile,
      field('추천 후보', 'Recommended candidates'): candidates,
    });
    final prompt = isEnglish
        ? '''You are an expert workout-partner matching coach. Write your entire answer in natural English only. Do not use Korean words, labels, or sentences, even when some source profile values are written in Korean. Interpret and translate Korean profile values into English rather than copying them. Use the nicknames exactly as provided; if a nickname or place is still in Korean, translate or romanize it so the answer contains no Korean characters.

Analyze only the actual member candidates in the data below. Do not analyze recruitment posts or team listings. For each candidate, cover these three points:
1. Candidate overview: summarize their workout style and key characteristics.
2. What we have in common: compare 1–2 details that are explicitly shared by both profiles.
3. A concrete activity suggestion: recommend a specific practice drill or game format that fits both people's skill, position, and goals.

Avoid generic praise or vague claims such as "you seem like a great match." Treat "Not specified" as missing information and never guess. Use each candidate's exact nickname. Analyze no more than two candidates, in no more than three concise sentences per candidate. Do not evaluate or change the app's match scores or ranking.

Profile data:
$payload'''
        : '''너는 운동 메이트 추천 코치다. 아래 공개 프로필 정보만 근거로 짧고 구체적으로 분석해줘.
아래 회원 후보만 분석하고 모집글이나 팀 모집 정보는 분석하지 마. 후보마다 다음 3가지를 작성해:
1. 상대 소개: 어떤 운동 스타일의 사람인지 핵심 특징을 요약.
2. 나와 비슷한 점: 두 프로필에 실제로 공통으로 적힌 항목을 1~2개 비교.
3. 함께할 운동 제안: 두 사람의 실력·포지션·목표에 맞는 구체적인 연습이나 경기 방식 제안.
일반적인 칭찬이나 '잘 맞을 것 같아요' 같은 뻔한 문장은 쓰지 마. 정보가 없으면 미설정이라고 하고 추측하지 마. 후보 닉네임을 사용하고, 최대 2명만 분석해. 점수나 추천 순위는 평가하거나 변경하지 마. 한국어로 후보당 3문장 이내로 답해.

프로필 데이터:
$payload''';

    try {
      final answer = await app.aiGateway.answer(
        [AiTurn(prompt, fromUser: true)],
        purpose: AiRequestPurpose.mateMatch,
        replyLanguage: replyLanguage,
      );
      if (!mounted || generation != _analysisGeneration) return;
      setState(() {
        _aiSummary = answer;
        _aiSummaryLanguage = isEnglish ? 'en' : 'ko';
        _aiAnalyzing = false;
      });
    } catch (error) {
      if (!mounted || generation != _analysisGeneration) return;
      final detail = error is AiFailure ? context.tr(error.message) : '$error';
      setState(() {
        _aiError = isEnglish
            ? 'AI analysis failed: $detail\nBasic match-score recommendations are still available.'
            : 'AI 분석에 실패했어요: $detail\n기본 매칭 점수 추천은 계속 사용할 수 있어요.';
        _aiAnalyzing = false;
      });
    }
  }

  void _showMemberDetails(
    BuildContext context,
    MemberProfile member,
    String sport,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final answers = member.answers[sport] ?? const <String, String>{};
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(child: Icon(sportIcon(sport))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          member.nickname,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        AppText(
                          '${member.common['region'] ?? '지역 미설정'} · $sport 메이트 · ${WorkoutTier.forXp(member.tierExperiencePoints).displayName}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppText(
                sport == '런닝'
                    ? '러닝 페이스 ${answers['pace'] ?? '미설정'} · 목표 거리 ${answers['distance'] ?? '미설정'}'
                    : '실력 ${answers['skill'] ?? '미설정'} · 포지션 ${answers['positions'] ?? '무관'}',
              ),
              const SizedBox(height: 6),
              AppText('선호 시간 ${member.common['times'] ?? '미설정'}'),
              AppText(
                '활동 티어 ${WorkoutTier.forXp(member.tierExperiencePoints).displayName} · ${member.tierExperiencePoints} XP',
              ),
              const SizedBox(height: 10),
              AppText(
                member.common['bio']?.trim().isNotEmpty == true
                    ? member.common['bio']!
                    : '등록된 자기소개가 없어요.',
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  editLeague(
                    context,
                    'meeting',
                    recipient: member.id,
                    sport: sport,
                  );
                },
                icon: const Icon(Icons.event_available),
                label: const AppText('운동 약속 제안 · 이 기기'),
              ),
              FilledButton.icon(
                onPressed: () async {
                  final text = context.tr(
                    '${member.nickname}님, 안녕하세요! $sport 같이 운동해보고 싶어서 연락드려요. 편한 시간에 이야기 나눠요.',
                  );
                  await Clipboard.setData(ClipboardData(text: text));
                  if (sheetContext.mounted) {
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: AppText('메이트 초대 문구를 복사했어요.')),
                    );
                  }
                },
                icon: const Icon(Icons.copy_rounded),
                label: const AppText('초대 문구 복사'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyMatchCriteria extends StatelessWidget {
  const _MyMatchCriteria({required this.profile, required this.sport});

  final MemberProfile profile;
  final String sport;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final answers = profile.answers[sport] ?? const <String, String>{};
    final isRunning = sport == '런닝';

    String value(String? raw, String fallback) {
      final text = raw?.trim() ?? '';
      return text.isEmpty ? fallback : text;
    }

    final criteria = <String>[
      value(profile.common['region'], '지역 미설정'),
      value(profile.common['times'], '시간 미설정'),
      '활동 티어 ${WorkoutTier.forXp(profile.tierExperiencePoints).displayName}',
      if (isRunning) ...[
        '페이스 ${value(answers['pace'], '미설정')}',
        '목표 거리 ${value(answers['distance'], '미설정')}',
      ] else ...[
        value(answers['skill'], '실력 미설정'),
        value(answers['positions'], '포지션 미설정'),
      ],
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withAlpha(150),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            '내 매칭 기준',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final item in criteria)
                Chip(
                  label: AppText(item),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: scheme.surface.withAlpha(220),
                  side: BorderSide(color: scheme.outlineVariant),
                  labelStyle: TextStyle(color: scheme.onSurface, fontSize: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MateSuggestion {
  const _MateSuggestion({
    required this.member,
    required this.score,
    required this.reasons,
  });

  final MemberProfile member;
  final int score;
  final List<String> reasons;
}

List<_MateSuggestion> _buildSuggestions(
  MemberProfile current,
  List<MemberProfile> profiles,
  String sport,
) {
  final suggestions = <_MateSuggestion>[];
  for (final candidate in profiles) {
    if (candidate.id == current.id || !candidate.sports.contains(sport)) {
      continue;
    }

    final result = MateMatcher.evaluate(
      me: current,
      candidate: candidate,
      sport: sport,
    );
    if (result.score <= 0) continue;

    suggestions.add(
      _MateSuggestion(
        member: candidate,
        score: result.score,
        reasons: result.reasons,
      ),
    );
  }

  suggestions.sort((a, b) => b.score.compareTo(a.score));
  return suggestions.take(12).toList();
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.suggestion, required this.onOpenMember});

  final _MateSuggestion suggestion;
  final VoidCallback onOpenMember;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final member = suggestion.member;
    final title = member.nickname;
    final subtitle =
        '${member.common['region'] ?? '지역 미설정'} · '
        '${member.common['times'] ?? '시간 미설정'} · '
        '${WorkoutTier.forXp(member.tierExperiencePoints).displayName}';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.person_rounded,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      AppText(
                        subtitle,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: AppText(
                    '${suggestion.score}점',
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final reason in suggestion.reasons.take(4))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: AppText(reason, style: const TextStyle(fontSize: 11)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onOpenMember,
              icon: const Icon(Icons.person_search_outlined),
              label: const AppText('프로필 및 초대 문구 보기'),
            ),
            if (member.isDemo)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: AppText(
                  '시연용 프로필',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
