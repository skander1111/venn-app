import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/rating_service.dart';

class ReputationTagsRow extends StatelessWidget {
  final Map<String, int> tags;
  final int maxTags;

  const ReputationTagsRow({
    super.key,
    required this.tags,
    this.maxTags = 4,
  });

  Color _tagColor(String tag) {
    if (kNegativeTags.contains(tag)) return Colors.redAccent;
    return AppTheme.rose;
  }

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();

    // Sort by count descending, take top N
    final sorted = tags.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(maxTags).toList();

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: top.map((entry) {
        final color = _tagColor(entry.key);
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: color.withOpacity(0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                entry.key,
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${entry.value}',
                style: TextStyle(
                  fontSize: 10,
                  color: color.withOpacity(0.7),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
