import 'package:flutter/material.dart';
import '../services/story_service.dart';
import '../theme/app_theme.dart';

class JoinableBadge extends StatelessWidget {
  final String joinable;
  final bool large;

  const JoinableBadge({
    super.key,
    required this.joinable,
    this.large = false,
  });

  StoryJoinable _parse() {
    switch (joinable) {
      case 'openToJoin':
        return StoryJoinable.openToJoin;
      case 'justSharing':
        return StoryJoinable.justSharing;
      default:
        return StoryJoinable.openToReplies;
    }
  }

  Color _color(StoryJoinable option) {
    switch (option) {
      case StoryJoinable.openToReplies:
        return AppTheme.blue;
      case StoryJoinable.openToJoin:
        return AppTheme.green;
      case StoryJoinable.justSharing:
        return AppTheme.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final option = _parse();
    final info = kJoinableOptions[option]!;
    final color = _color(option);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 8,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            info['emoji']!,
            style: TextStyle(fontSize: large ? 13 : 11),
          ),
          const SizedBox(width: 5),
          Text(
            info['label']!,
            style: TextStyle(
              fontSize: large ? 12 : 10,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
