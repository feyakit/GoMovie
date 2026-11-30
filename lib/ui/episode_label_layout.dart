import 'dart:math' as math;

import 'package:flutter/material.dart';

const descriptiveEpisodeMinCardWidth = 280.0;
const descriptiveEpisodeMaxColumns = 2;
const descriptiveEpisodeLineHeight = 1.3;
const descriptiveEpisodeHorizontalPadding = 10.0;
const descriptiveEpisodeVerticalPadding = 8.0;
const descriptiveEpisodeMinHeight = 52.0;
const descriptiveEpisodeMeasureSlack = 4.0;
const descriptiveEpisodeIconReserve = 18.0;
const descriptiveEpisodeCurrentExtra = 10.0;

int descriptiveEpisodeColumns(
  double width, {
  required double gap,
  double minCardWidth = descriptiveEpisodeMinCardWidth,
  int maxColumns = descriptiveEpisodeMaxColumns,
}) {
  if (width <= 0 || maxColumns < 1) return 1;
  final columns = ((width + gap) / (minCardWidth + gap)).floor();
  return columns.clamp(1, maxColumns);
}

TextStyle descriptiveEpisodeTextStyle({
  required Color color,
  required FontWeight fontWeight,
  double fontSize = 13,
}) => TextStyle(
  color: color,
  fontSize: fontSize,
  height: descriptiveEpisodeLineHeight,
  fontWeight: fontWeight,
);

double descriptiveEpisodeTextHeight({
  required String label,
  required double maxWidth,
  required TextStyle style,
  required TextScaler textScaler,
  double horizontalPadding = descriptiveEpisodeHorizontalPadding,
  double verticalPadding = descriptiveEpisodeVerticalPadding,
  double reservedWidth = 0,
  double extraHeight = 0,
  double minHeight = descriptiveEpisodeMinHeight,
}) {
  final textWidth = math.max(
    1.0,
    maxWidth - horizontalPadding * 2 - reservedWidth,
  );
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: null,
  )..layout(maxWidth: textWidth);
  return math.max(
    minHeight,
    painter.height +
        verticalPadding * 2 +
        extraHeight +
        descriptiveEpisodeMeasureSlack,
  );
}

List<double> descriptiveEpisodeRowHeights({
  required List<String> labels,
  required int columns,
  required double cellWidth,
  required TextScaler textScaler,
  required TextStyle Function(int index) styleFor,
  double horizontalPadding = descriptiveEpisodeHorizontalPadding,
  double verticalPadding = descriptiveEpisodeVerticalPadding,
  double minHeight = descriptiveEpisodeMinHeight,
  double Function(int index)? extraHeight,
  double Function(int index)? reservedWidth,
}) {
  if (labels.isEmpty || columns < 1) return const [];
  final heights = List<double>.filled(
    (labels.length / columns).ceil(),
    minHeight,
  );
  for (var index = 0; index < labels.length; index++) {
    final measured = descriptiveEpisodeTextHeight(
      label: labels[index],
      maxWidth: cellWidth,
      style: styleFor(index),
      textScaler: textScaler,
      horizontalPadding: horizontalPadding,
      verticalPadding: verticalPadding,
      reservedWidth: reservedWidth?.call(index) ?? 0,
      extraHeight: extraHeight?.call(index) ?? 0,
      minHeight: minHeight,
    );
    final row = index ~/ columns;
    if (measured > heights[row]) heights[row] = measured;
  }
  return heights;
}
