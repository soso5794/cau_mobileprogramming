import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';

import '../design/app_section_switcher.dart';
import '../design/tab_scroll_to_top.dart';
import '../design/app_header.dart';

/// Shared two-way navigation for community discovery modes.
class CommunityCategories extends StatelessWidget {
  const CommunityCategories({
    super.key,
    required this.showMates,
    required this.onChanged,
  });

  final bool showMates;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 7, 16, 5),
    child: AppSectionSwitcher(
      height: 42,
      selectedIndex: showMates ? 1 : 0,
      onSelected: (index) => onChanged(index == 1),
      options: const [
        SectionTabOption(
          label: '모임',
          icon: Icons.groups_outlined,
          key: Key('community-category-groups'),
        ),
        SectionTabOption(
          label: '운동 메이트',
          icon: Icons.person_search_outlined,
          key: Key('community-category-mates'),
        ),
      ],
    ),
  );
}

/// Shared subtabs for community and mate-matching pages.
class CommunitySubtabs extends StatelessWidget {
  const CommunitySubtabs({
    super.key,
    required this.labels,
    required this.keys,
    required this.second,
    required this.onChanged,
    this.position,
  });

  final List<String> labels;
  final List<String> keys;
  final bool second;
  final ValueChanged<bool> onChanged;
  final double? position;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 1, 16, 3),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: scheme.outlineVariant.withAlpha(150)),
          ),
        ),
        child: Stack(
          children: [
            Row(
              children: [
                for (var index = 0; index < 2; index++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: index == (second ? 1 : 0),
                      child: InkWell(
                        key: Key(keys[index]),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(10),
                        ),
                        onTap: () => onChanged(index == 1),
                        child: SizedBox(
                          height: 42,
                          child: Column(
                            children: [
                              Expanded(
                                child: Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        index == 0
                                            ? Icons.search_rounded
                                            : Icons.history_rounded,
                                        size: 17,
                                        color:
                                            (second ? index == 1 : index == 0)
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                      // 좁은 화면·큰 글씨에서는 말줄임(…)으로 칸 안에 맞춘다
                                      Flexible(
                                        child: AppText(
                                          labels[index],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color:
                                                (second
                                                    ? index == 1
                                                    : index == 0)
                                                ? scheme.primary
                                                : scheme.onSurfaceVariant,
                                            fontSize: 13,
                                            fontWeight:
                                                (second
                                                    ? index == 1
                                                    : index == 0)
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: Align(
                  alignment: AlignmentDirectional(
                    -1 + 2 * (position ?? (second ? 1.0 : 0.0)).clamp(0.0, 1.0),
                    1,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: .5,
                    child: Container(
                      key: Key('${keys.first}-indicator'),
                      height: 3,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two community modes share paging, selection motion and scroll ownership.
class CommunitySubtabPager extends StatefulWidget {
  const CommunitySubtabPager({
    super.key,
    required this.labels,
    required this.keys,
    required this.children,
    this.active = true,
    this.onChanged,
    this.leading,
  }) : assert(labels.length == 2),
       assert(keys.length == 2),
       assert(children.length == 2);

  final List<String> labels;
  final List<String> keys;
  final List<Widget> children;
  final bool active;
  final ValueChanged<bool>? onChanged;
  final Widget? leading;

  @override
  State<CommunitySubtabPager> createState() => _CommunitySubtabPagerState();
}

class _CommunitySubtabPagerState extends State<CommunitySubtabPager>
    with SingleTickerProviderStateMixin {
  final _pages = PageController(keepPage: false);
  late final _indicator = AnimationController.unbounded(vsync: this);
  int _current = 0;
  double _lastPosition = 0;
  bool _selectingDirectly = false;

  @override
  void initState() {
    super.initState();
    _pages.addListener(_followPage);
  }

  void _followPage() {
    if (_selectingDirectly || !_pages.hasClients) return;
    final position = (_pages.page ?? _current.toDouble()).clamp(0.0, 1.0);
    if ((position - _lastPosition).abs() < .000001) return;
    _lastPosition = position;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _indicator.stop();
    _indicator.value = position;
  }

  void _pageChanged(int index) {
    if (_current != index) {
      setState(() => _current = index);
      widget.onChanged?.call(index == 1);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _indicator.value = index.toDouble();
    }
  }

  void _select(bool second) {
    final index = second ? 1 : 0;
    _selectingDirectly = true;
    try {
      _pages.jumpToPage(index);
      _lastPosition = index.toDouble();
      _pageChanged(index);
    } finally {
      _selectingDirectly = false;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _indicator.value = index.toDouble();
    } else {
      _indicator.animateTo(
        index.toDouble(),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pages.removeListener(_followPage);
    _pages.dispose();
    _indicator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = AnimatedBuilder(
      animation: _indicator,
      builder: (context, _) => CommunitySubtabs(
        labels: widget.labels,
        keys: widget.keys,
        second: _current == 1,
        position: MediaQuery.disableAnimationsOf(context)
            ? _current.toDouble()
            : _indicator.value,
        onChanged: _select,
      ),
    );
    final pages = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          ...ScrollConfiguration.of(context).dragDevices,
          PointerDeviceKind.mouse,
        },
      ),
      child: PageView(
        key: Key('${widget.keys.first}-pages'),
        controller: _pages,
        onPageChanged: _pageChanged,
        children: [
          for (var index = 0; index < 2; index++)
            _CommunityPage(
              key: ValueKey('${widget.keys[index]}-page'),
              child: TickerMode(
                enabled: widget.active && index == _current,
                child: ExcludeFocus(
                  excluding: !widget.active || index != _current,
                  child: ExcludeSemantics(
                    excluding: !widget.active || index != _current,
                    child: TabScrollToTop(
                      tabIndex: 1,
                      active: widget.active && index == _current,
                      child: widget.children[index],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (widget.leading != null) {
      return AppHeaderBody(
        header: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [widget.leading!, tabs],
            ),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: pages,
          ),
        ),
      );
    }
    return Column(
      children: [
        tabs,
        Expanded(child: pages),
      ],
    );
  }
}

class _CommunityPage extends StatefulWidget {
  const _CommunityPage({super.key, required this.child});
  final Widget child;

  @override
  State<_CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<_CommunityPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
