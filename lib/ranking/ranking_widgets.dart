import 'package:flutter/material.dart';
import '../models/sport_icons.dart';
import 'ranking_data.dart';

/// 랭킹 종목 → 앱에서 쓰는 종목 이름 ('농구' · '축구' · '런닝').
String sportNameOf(RankingSport sport) => switch (sport) {
  RankingSport.basketball => '농구',
  RankingSport.soccer => '축구',
  RankingSport.running => '런닝',
};

/// 종목 색: 앱 전체 공용 [sportColor]를 그대로 써서 지도·커뮤니티와 같은 색이 나온다.
Color rankingSportColor(RankingSport sport) => sportColor(sportNameOf(sport));

/// 메달 색 (1위 금 · 2위 은 · 3위 동). 4위부터는 null.
(Color, Color)? medalColors(int rank) => switch (rank) {
  1 => (const Color(0xFFF5B301), const Color(0xFFFFE08A)),
  2 => (const Color(0xFF8E9AAF), const Color(0xFFDCE2EA)),
  3 => (const Color(0xFFC2702F), const Color(0xFFF2C39C)),
  _ => null,
};

/// 순위 숫자 배지. 1~3위는 메달 색 그라데이션, 그 아래는 회색.
class RankBadge extends StatelessWidget {
  const RankBadge({super.key, required this.rank, this.size = 34});
  final int rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final medal = medalColors(rank);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: medal == null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [medal.$2, medal.$1],
              ),
        color: medal == null ? scheme.surfaceContainerHigh : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Text(
            '$rank',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: size * 0.45,
              color: medal == null ? scheme.onSurface : Colors.white,
              shadows: medal == null
                  ? null
                  : const [Shadow(color: Colors.black26, blurRadius: 2)],
            ),
          ),
        ),
      ),
    );
  }
}

IconData rankingSportIcon(RankingSport sport) => switch (sport) {
  RankingSport.basketball => Icons.sports_basketball_outlined,
  RankingSport.soccer => Icons.sports_soccer,
  RankingSport.running => Icons.directions_run_rounded,
};

/// A short personal summary above the podium; grows only when content needs it.
class PersonalRankingSummary extends StatelessWidget {
  const PersonalRankingSummary({
    super.key,
    required this.sport,
    required this.mine,
    required this.pending,
  });

  final RankingSport sport;
  final List<RankedSportEntry> mine;
  final List<SportRankingEntry> pending;

  @override
  Widget build(BuildContext context) {
    final entries = [...mine.map((row) => row.entry), ...pending];
    final mixed = entries.any((e) => e.isDemo) && entries.any((e) => !e.isDemo);
    final source = entries.isEmpty
        ? null
        : mixed
        ? '예시 · 운영자 입력'
        : entries.every((e) => e.isDemo)
        ? '예시'
        : '기기 기록';
    final accent = rankingSportColor(sport);
    return Container(
      key: const Key('ranking-mine-summary'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        // 종목 색 그라데이션 + 흰 글씨 (대비가 충분하도록 진한 쪽을 바탕으로)
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(accent, Colors.black, 0.35)!,
            Color.lerp(accent, Colors.black, 0.1)!,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  sport == RankingSport.running ? '내 순위' : '내 팀 순위',
                  key: const Key('ranking-mine-title'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (source != null)
                  Text(source, style: const TextStyle(fontSize: 11)),
              ],
            ),
            const SizedBox(height: 4),
            if (entries.isEmpty)
              Text(
                sport == RankingSport.running
                    ? '이 거리에서 내 계정에 연결된 완주 기록이 없어요.'
                    : '내 계정에 연결된 팀 성적이 없어요.',
                style: const TextStyle(fontSize: 13),
              ),
            for (var i = 0; i < mine.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _PersonalRankingLine(row: mine[i], showSource: mixed),
            ],
            for (var i = 0; i < pending.length; i++) ...[
              if (mine.isNotEmpty || i > 0) const SizedBox(height: 6),
              Tooltip(
                message:
                    '${pending[i].name} · ${pending[i].detailLabel} · ${pending[i].isDemo ? '예시' : '기기 기록'}',
                child: Text(
                  '${pending[i].name} · 집계 대기\n${sport == RankingSport.basketball ? '최소 5경기부터 순위에 포함돼요.' : '첫 경기 성적이 등록되면 표시돼요.'}',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PersonalRankingLine extends StatelessWidget {
  const _PersonalRankingLine({required this.row, required this.showSource});

  final RankedSportEntry row;
  final bool showSource;

  @override
  Widget build(BuildContext context) {
    final nameStyle = DefaultTextStyle.of(
      context,
    ).style.copyWith(fontSize: 14, fontWeight: FontWeight.w800);
    final entry = row.entry;
    final name = '${row.rankLabel} · ${entry.name}';
    final pace = entry.sport == RankingSport.running
        ? ' · ${entry.averagePaceLabel}'
        : '';
    final detail = '${entry.detailLabel.split(' · ').first}$pace';
    final score = TextSpan(
      style: nameStyle,
      children: [
        TextSpan(text: entry.valueLabel),
        TextSpan(
          text:
              ' · $detail${showSource ? ' · ${entry.isDemo ? '예시' : '기기 기록'}' : ''}',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
        ),
      ],
    );
    return Tooltip(
      message:
          '$name · ${entry.valueLabel} · ${entry.detailLabel}$pace · ${entry.isDemo ? '예시' : '기기 기록'}',
      child: LayoutBuilder(
        builder: (context, constraints) {
          double textWidth(InlineSpan text) {
            final painter = TextPainter(
              text: text,
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout();
            final width = painter.width;
            painter.dispose();
            return width;
          }

          final label = Text(
            name,
            key: Key('ranking-mine-${entry.id}'),
            style: nameStyle,
          );
          final value = Text.rich(score);
          if (textWidth(TextSpan(text: name, style: nameStyle)) +
                  textWidth(score) +
                  12 >
              constraints.maxWidth) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, const SizedBox(height: 2), value],
            );
          }
          return Row(
            children: [
              Expanded(child: label),
              const SizedBox(width: 12),
              value,
            ],
          );
        },
      ),
    );
  }
}

class RankingPodium extends StatelessWidget {
  const RankingPodium({
    super.key,
    required this.rows,
    this.accountId,
    this.onOpen,
  });
  final void Function(SportRankingEntry)? onOpen;
  final List<RankedSportEntry> rows;
  final String? accountId;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact =
          rows.length > 3 ||
          constraints.maxWidth < 290 ||
          MediaQuery.textScalerOf(context).scale(14) > 21;
      final distinctPodium =
          rows.length == 3 &&
          rows[0].rank == 1 &&
          rows[1].rank == 2 &&
          rows[2].rank == 3;
      final ordered = !compact && distinctPodium
          ? [rows[1], rows[0], rows[2]]
          : rows;
      if (compact) {
        return Column(
          children: [
            for (final row in ordered)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: onOpen == null ? null : () => onOpen!(row.entry),
                  child: _PodiumCard(
                    row: row,
                    mine: row.entry.belongsTo(accountId),
                  ),
                ),
              ),
          ],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in ordered)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: onOpen == null ? null : () => onOpen!(row.entry),
                    child: _PodiumCard(
                      row: row,
                      mine: row.entry.belongsTo(accountId),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _PodiumCard extends StatelessWidget {
  const _PodiumCard({required this.row, required this.mine});
  final RankedSportEntry row;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final medal = medalColors(row.rank);
    final accent = rankingSportColor(row.entry.sport);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // 메달 색을 옅게 깐 카드: 위쪽은 메달 색, 아래로 갈수록 카드 바탕색
    final tint = medal == null
        ? scheme.surfaceContainerLow
        : Color.lerp(medal.$2, scheme.surface, dark ? 0.75 : 0.35)!;
    return Container(
      key: Key('ranking-podium-${row.entry.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint, scheme.surface],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: mine
              ? scheme.primary
              : (medal?.$1.withValues(alpha: 0.55) ?? scheme.outlineVariant),
          width: mine ? 2.5 : 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RankBadge(rank: row.rank, size: row.rank == 1 ? 40 : 34),
          const SizedBox(height: 4),
          Text(
            row.rankLabel,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          CircleAvatar(
            backgroundColor: accent.withValues(alpha: 0.15),
            foregroundColor: accent,
            child: Icon(rankingSportIcon(row.entry.sport)),
          ),
          const SizedBox(height: 8),
          Tooltip(
            message: row.entry.name,
            child: Text(
              row.entry.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            row.entry.valueLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            row.entry.sport == RankingSport.running
                ? row.entry.averagePaceLabel
                : row.entry.detailLabel.replaceFirst(' · ', '\n'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          if (mine) ...[
            const SizedBox(height: 4),
            Text(
              row.entry.sport == RankingSport.running ? '내 기록' : '내 팀',
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          Text(
            row.entry.isDemo ? '예시' : '기기 기록',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class SportRankingRow extends StatelessWidget {
  const SportRankingRow({super.key, required this.row, required this.mine});
  final RankedSportEntry row;
  final bool mine;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: Key('ranking-row-${row.entry.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: mine ? scheme.primaryContainer : scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: mine ? scheme.primary : scheme.outlineVariant,
          width: mine ? 1.6 : 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${row.rankLabel} · ${row.entry.name}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${row.entry.sport == RankingSport.running ? row.entry.averagePaceLabel : row.entry.detailLabel} · ${row.entry.isDemo ? '예시' : '기기 기록'}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          );
          final value = Text(
            row.entry.valueLabel,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          );
          if (constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(14) > 21) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [content, const SizedBox(height: 6), value],
            );
          }
          return Row(
            children: [
              RankBadge(rank: row.rank, size: 32),
              const SizedBox(width: 12),
              Expanded(child: content),
              const SizedBox(width: 12),
              value,
            ],
          );
        },
      ),
    );
  }
}
