import 'package:flutter/material.dart';

import '../../models.dart';
import '../detail/detail_routes.dart';

class PlaybackFileLabel extends StatelessWidget {
  const PlaybackFileLabel({
    super.key,
    required this.episode,
    required this.style,
    this.dramaTitle,
    this.textAlign,
  });

  final Episode episode;
  final TextStyle style;
  final String? dramaTitle;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final file = descriptiveEpisodeName(episode);
    final numeric = dramaTitle == null
        ? '第 ${episode.number} 集'
        : '$dramaTitle 第 ${episode.number} 集';
    final text = file == null
        ? numeric
        : dramaTitle == null
        ? file
        : '$dramaTitle · $file';
    return Text(
      text,
      textAlign: textAlign,
      softWrap: file != null,
      maxLines: file == null ? 1 : null,
      overflow: file == null ? TextOverflow.ellipsis : TextOverflow.clip,
      style: style,
    );
  }
}
