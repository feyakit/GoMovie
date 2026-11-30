import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models.dart';
import '../episode_label_layout.dart';
import '../theme/motion.dart';
import '../widgets/cover_image.dart';
import '../widgets/focus_ring.dart';
import 'detail_metrics.dart';
import 'detail_routes.dart';

class DetailEpisodeGrid extends StatelessWidget {
  const DetailEpisodeGrid({
    super.key,
    required this.entries,
    required this.metrics,
    required this.currentIndex,
    required this.onPick,
    this.currentKey,
  });

  final List<RouteEntry> entries;
  final DetailMetrics metrics;
  final int? currentIndex;
  final ValueChanged<int> onPick;
  final Key? currentKey;

  @override
  Widget build(BuildContext context) {
    final current = currentIndex;
    final descriptive = episodesUseDescriptiveLayout(entries);
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = math.max(12.0, metrics.cellText - 1.5);
    final m = metrics;
    Widget cell(int offset) {
      final entry = entries[offset];
      final index = entry.index;
      final episode = entry.episode;
      return _EpisodeCell(
        key: index == current
            ? currentKey
            : ValueKey('episode-$index-${episode.number}'),
        episode: episode,
        label: entry.label,
        descriptive: descriptive,
        metrics: m,
        current: index == current,
        watched: current != null && index < current,
        onPressed: () => onPick(index),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = descriptive
            ? descriptiveEpisodeColumns(constraints.maxWidth, gap: m.cellGap)
            : m.columnsFor(constraints.maxWidth);
        final cellWidth = columns <= 1
            ? constraints.maxWidth
            : math.max(
                0.0,
                (constraints.maxWidth - m.cellGap * (columns - 1)) / columns,
              );
        final heights = descriptive
            ? descriptiveEpisodeRowHeights(
                labels: [for (final entry in entries) entry.label],
                columns: columns,
                cellWidth: cellWidth,
                textScaler: scaler,
                minHeight: m.cell,
                styleFor: (index) {
                  final entry = entries[index];
                  final playing = entry.index == current;
                  final seen = current != null && entry.index < current;
                  return descriptiveEpisodeTextStyle(
                    color: const Color(0xFF000000),
                    fontSize: fontSize,
                    fontWeight: playing
                        ? FontWeight.w800
                        : seen
                        ? FontWeight.w400
                        : FontWeight.w600,
                  );
                },
                extraHeight: (index) => entries[index].index == current
                    ? descriptiveEpisodeCurrentExtra
                    : 0,
              )
            : List<double>.filled(
                entries.isEmpty ? 0 : (entries.length / columns).ceil(),
                math.max(m.cell, scaler.scale(m.cellText) + 28),
              );
        final fade = Motion.of(context, Motion.medium);
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: fade == Duration.zero ? 1 : 0, end: 1),
          duration: fade,
          curve: Motion.standard,
          builder: (context, value, child) =>
              Opacity(opacity: value, child: child),
          child: Column(
            spacing: m.cellGap,
            children: [
              for (var row = 0; row < entries.length; row += columns)
                SizedBox(
                  height: heights[row ~/ columns],
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: m.cellGap,
                    children: [
                      for (var offset = row; offset < row + columns; offset++)
                        Expanded(
                          child: offset < entries.length
                              ? cell(offset)
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _EpisodeCell extends StatelessWidget {
  const _EpisodeCell({
    super.key,
    required this.episode,
    required this.label,
    required this.descriptive,
    required this.metrics,
    required this.current,
    required this.watched,
    required this.onPressed,
  });
  final Episode episode;
  final String label;
  final bool descriptive;
  final DetailMetrics metrics;
  final bool current;
  final bool watched;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(metrics.cellRadius);
    return FocusRing(
      radius: metrics.cellRadius,
      child: Semantics(
        button: true,
        label: '$label${episode.vip ? '，VIP' : ''}',
        excludeSemantics: true,
        child: Material(
          color: current ? colors.primaryContainer : colors.surfaceContainer,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    descriptive ? descriptiveEpisodeHorizontalPadding : 4,
                    descriptive ? descriptiveEpisodeVerticalPadding : 2,
                    descriptive ? descriptiveEpisodeHorizontalPadding : 4,
                    descriptive
                        ? descriptiveEpisodeVerticalPadding +
                              (current ? descriptiveEpisodeCurrentExtra : 0)
                        : 2,
                  ),
                  child: descriptive
                      ? Align(
                          alignment: Alignment.topLeft,
                          child: Text(
                            label,
                            softWrap: true,
                            textAlign: TextAlign.start,
                            style: descriptiveEpisodeTextStyle(
                              color: current
                                  ? colors.onPrimaryContainer
                                  : watched
                                  ? colors.onSurfaceVariant
                                  : colors.onSurface,
                              fontSize: math.max(12.0, metrics.cellText - 1.5),
                              fontWeight: current
                                  ? FontWeight.w800
                                  : watched
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: metrics.cellText,
                              fontWeight: current
                                  ? FontWeight.w800
                                  : watched
                                  ? FontWeight.w400
                                  : FontWeight.w600,
                              color: current
                                  ? colors.onPrimaryContainer
                                  : watched
                                  ? colors.onSurfaceVariant
                                  : colors.onSurface,
                            ),
                          ),
                        ),
                ),
                if (current)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: _NowPlayingBars(color: colors.primary),
                  ),
                if (episode.vip)
                  Positioned(
                    right: 5,
                    top: 4,
                    child: Text(
                      'VIP',
                      style: TextStyle(
                        fontSize: metrics.cellText - 7,
                        fontWeight: FontWeight.w800,
                        color: dark ? vipGold : const Color(0xFFB08200),
                      ),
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

class _NowPlayingBars extends StatefulWidget {
  const _NowPlayingBars({required this.color});
  final Color color;

  @override
  State<_NowPlayingBars> createState() => _NowPlayingBarsState();
}

class _NowPlayingBarsState extends State<_NowPlayingBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final t = _controller.value * math.pi * 2;
      double h(double phase) => 4 + 6 * (0.5 + 0.5 * math.sin(t + phase));
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 2,
        children: [
          for (final phase in const [0.0, 1.8, 3.4])
            Container(
              width: 2.5,
              height: h(phase),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      );
    },
  );
}
