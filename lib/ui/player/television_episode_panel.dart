import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models.dart';
import '../detail/detail_routes.dart';

class TelevisionEpisodePanel extends StatefulWidget {
  const TelevisionEpisodePanel({
    super.key,
    required this.episodes,
    required this.current,
    required this.onPick,
    required this.onClose,
  });

  final List<Episode> episodes;
  final int current;
  final ValueChanged<int> onPick;
  final VoidCallback onClose;

  @override
  State<TelevisionEpisodePanel> createState() => _TelevisionEpisodePanelState();
}

class _TelevisionEpisodePanelState extends State<TelevisionEpisodePanel> {
  final _scope = FocusNode(debugLabel: 'tv-episode-panel');
  final _routeNodes = <FocusNode>[];
  final _itemNodes = <FocusNode>[];
  final _itemKeys = <GlobalKey>[];
  late final List<EpisodeRoute> _routes = extractDetailRoutes(widget.episodes);
  late int _route = _initialRoute();

  List<RouteEntry> get _entries {
    if (_routes.isEmpty) {
      return [
        for (final (index, episode) in widget.episodes.indexed)
          (
            episode: episode,
            index: index,
            label: compactEpisodeLabel(episode.title, episode.number),
          ),
      ];
    }
    final route = _routes[_route.clamp(0, _routes.length - 1)];
    return [
      for (final item in route.entries)
        (
          episode: item.episode,
          index: item.index,
          label: compactEpisodeLabel(item.label, item.episode.number),
        ),
    ];
  }

  int _initialRoute() {
    if (_routes.isEmpty) return 0;
    final found = _routes.indexWhere(
      (route) => route.entries.any((entry) => entry.index == widget.current),
    );
    return found < 0 ? 0 : found;
  }

  @override
  void initState() {
    super.initState();
    _syncNodes();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusEntry(_localCurrent(), scroll: true);
    });
  }

  @override
  void didUpdateWidget(TelevisionEpisodePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNodes();
  }

  @override
  void dispose() {
    _scope.dispose();
    for (final node in [..._routeNodes, ..._itemNodes]) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncNodes() {
    while (_routeNodes.length < _routes.length) {
      _routeNodes.add(FocusNode(debugLabel: 'tv-episode-route'));
    }
    while (_itemNodes.length < _entries.length) {
      _itemNodes.add(FocusNode(debugLabel: 'tv-episode-item'));
      _itemKeys.add(GlobalKey());
    }
  }

  int _localCurrent() {
    final found = _entries.indexWhere((entry) => entry.index == widget.current);
    return found < 0 ? 0 : found;
  }

  int get _focusedEntry =>
      _itemNodes.indexWhere((node) => node.hasPrimaryFocus);

  bool get _routeFocused => _routeNodes.any((node) => node.hasPrimaryFocus);

  void _focusEntry(int index, {required bool scroll}) {
    if (_entries.isEmpty) return;
    final local = index.clamp(0, _entries.length - 1);
    _itemNodes[local].requestFocus();
    if (!scroll) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _itemKeys[local].currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.4,
        duration: const Duration(milliseconds: 150),
      );
    });
  }

  void _selectRoute(int index, {required bool focusEntry}) {
    if (index == _route || index < 0 || index >= _routes.length) return;
    setState(() => _route = index);
    if (!focusEntry) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final local = _entries.indexWhere(
        (entry) => entry.index == widget.current,
      );
      _focusEntry(local < 0 ? 0 : local, scroll: true);
    });
  }

  void _activateFocused() {
    final local = _focusedEntry;
    if (local < 0 || local >= _entries.length) return;
    widget.onPick(_entries[local].index);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.browserBack) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.gameButtonA) {
      if (_routeFocused) {
        _focusEntry(0, scroll: true);
      } else {
        _activateFocused();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      if (_routeFocused && _route > 0) {
        final next = _route - 1;
        _selectRoute(next, focusEntry: false);
        _routeNodes[next].requestFocus();
      } else if (!_routeFocused) {
        widget.onClose();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight && _routeFocused) {
      if (_route + 1 < _routes.length) {
        final next = _route + 1;
        _selectRoute(next, focusEntry: false);
        _routeNodes[next].requestFocus();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      if (_routeFocused) return KeyEventResult.handled;
      final local = _focusedEntry;
      if (local <= 0 && _routes.length > 1) {
        _routeNodes[_route].requestFocus();
      } else {
        _focusEntry(local < 0 ? 0 : local - 1, scroll: true);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      if (_routeFocused) {
        _focusEntry(_localCurrent(), scroll: true);
      } else {
        final local = _focusedEntry;
        _focusEntry(local < 0 ? 0 : local + 1, scroll: true);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final entries = _entries;
    final descriptive = episodesUseDescriptiveLayout(entries);
    final width = (MediaQuery.sizeOf(context).width * .46).clamp(360.0, 680.0);
    return Focus(
      focusNode: _scope,
      onKeyEvent: _onKey,
      child: Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: const Color(0xF2101014),
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
                  child: Text(
                    '选集',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_routes.length > 1)
                  SizedBox(
                    height: 56,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      itemCount: _routes.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        return ListenableBuilder(
                          listenable: _routeNodes[index],
                          builder: (context, _) => _RouteChip(
                            node: _routeNodes[index],
                            label: _routes[index].name,
                            selected: index == _route,
                            onTap: () => _selectRoute(index, focusEntry: true),
                          ),
                        );
                      },
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    itemCount: entries.length,
                    itemBuilder: (context, local) {
                      final entry = entries[local];
                      final current = entry.index == widget.current;
                      final file = descriptiveEpisodeName(entry.episode);
                      return ListenableBuilder(
                        key: _itemKeys[local],
                        listenable: _itemNodes[local],
                        builder: (context, _) {
                          final focused = _itemNodes[local].hasPrimaryFocus;
                          final color = focused
                              ? colors.onPrimary
                              : current
                              ? colors.primary
                              : Colors.white.withValues(alpha: .92);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: focused
                                  ? colors.primary
                                  : current
                                  ? Colors.white.withValues(alpha: .08)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                focusNode: _itemNodes[local],
                                onTap: () => widget.onPick(entry.index),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    descriptive ? 12 : 10,
                                    16,
                                    descriptive ? 12 : 10,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    spacing: 10,
                                    children: [
                                      SizedBox(
                                        width: 22,
                                        child: current
                                            ? Icon(
                                                Icons.play_arrow_rounded,
                                                size: 20,
                                                color: color,
                                              )
                                            : null,
                                      ),
                                      Expanded(
                                        child: Text(
                                          file ?? entry.label,
                                          softWrap: file != null,
                                          maxLines: file == null ? 1 : null,
                                          overflow: file == null
                                              ? TextOverflow.ellipsis
                                              : TextOverflow.clip,
                                          style: TextStyle(
                                            color: color,
                                            fontSize: descriptive ? 18 : 20,
                                            height: descriptive ? 1.35 : 1.2,
                                            fontWeight: current || focused
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RouteChip extends StatelessWidget {
  const _RouteChip({
    required this.node,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final FocusNode node;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final focused = node.hasPrimaryFocus;
    return Material(
      color: focused
          ? colors.primary
          : selected
          ? Colors.white.withValues(alpha: .14)
          : Colors.white.withValues(alpha: .06),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        focusNode: node,
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: focused ? colors.onPrimary : Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
