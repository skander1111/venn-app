import 'package:flutter/material.dart';
import '../services/story_service.dart';
import '../theme/app_theme.dart';

class IntentBadge extends StatelessWidget {
  final String intent;
  final bool large;

  const IntentBadge({
    super.key,
    required this.intent,
    this.large = false,
  });

  String _emoji() {
    final match = kStoryIntents.firstWhere(
      (i) => i['label'] == intent,
      orElse: () => {'emoji': '✨'},
    );
    return match['emoji']!;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 14 : 10,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: AppTheme.green.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.green.withOpacity(0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _emoji(),
            style: TextStyle(fontSize: large ? 14 : 11),
          ),
          const SizedBox(width: 5),
          Text(
            intent,
            style: TextStyle(
              fontSize: large ? 13 : 11,
              color: AppTheme.green,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
