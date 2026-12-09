import 'package:flutter/material.dart';
import '../models/user_intent.dart';

class IntentBadgeRow extends StatelessWidget {
  final List<String> intents;
  final bool large;

  const IntentBadgeRow({
    super.key,
    required this.intents,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    if (intents.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: intents.map((intentStr) {
        final intent = UserIntentExtension.fromString(intentStr);
        return _UserIntentChip(intent: intent, large: large);
      }).toList(),
    );
  }
}

class _UserIntentChip extends StatelessWidget {
  final UserIntent intent;
  final bool large;

  const _UserIntentChip({required this.intent, required this.large});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 8,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: intent.color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: intent.color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            intent.emoji,
            style: TextStyle(fontSize: large ? 14 : 11),
          ),
          const SizedBox(width: 5),
          Text(
            intent.label,
            style: TextStyle(
              fontSize: large ? 13 : 11,
              color: intent.color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
