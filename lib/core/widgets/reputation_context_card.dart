import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import '../theme/app_theme.dart';

class ReputationContextCard extends StatelessWidget {
  final Map<String, double> contextScores;
  final Map<String, String> contextTopTags;

  const ReputationContextCard({
    super.key,
    required this.contextScores,
    required this.contextTopTags,
  });

  static ReputationContextCard? buildIfNeeded({
    required Map<String, dynamic> data,
  }) {
    final scores = Map<String, double>.from(
      (data['reputationByContext'] as Map<String, dynamic>?)
              ?.map((k, v) => MapEntry(k, (v as num).toDouble())) ??
          {},
    );

    final tags = Map<String, String>.from(
      (data['reputationTopTagsByContext'] as Map<String, dynamic>?)
              ?.map((k, v) => MapEntry(k, v.toString())) ??
          {},
    );

    if (scores.isEmpty) return null;

    return ReputationContextCard(
      contextScores: scores,
      contextTopTags: tags,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildItems();
    if (items.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VennColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'REPUTATION BY CONTEXT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMuted,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 14),
          ...items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ContextRow(item: item),
              )),
        ],
      ),
    );
  }

  List<_ContextItem> _buildItems() {
    const contextMeta = {
      'chat': {'emoji': '💬', 'label': 'Chats', 'color': 0xFF4CC9F0},
      'match': {'emoji': '❤️', 'label': 'Matches', 'color': 0xFFE8426A},
      'group': {'emoji': '👥', 'label': 'Groups', 'color': 0xFF06D6A0},
      'story': {'emoji': '📸', 'label': 'Stories', 'color': 0xFF4361EE},
    };

    final items = <_ContextItem>[];
    for (final entry in contextScores.entries) {
      final meta = contextMeta[entry.key];
      if (meta == null || entry.value == 0) continue;
      items.add(_ContextItem(
        emoji: meta['emoji'] as String,
        label: meta['label'] as String,
        score: entry.value,
        topTag: contextTopTags[entry.key],
        color: Color(meta['color'] as int),
      ));
    }

    items.sort((a, b) => b.score.compareTo(a.score));
    return items;
  }
}

class _ContextItem {
  final String emoji;
  final String label;
  final double score;
  final String? topTag;
  final Color color;

  const _ContextItem({
    required this.emoji,
    required this.label,
    required this.score,
    required this.topTag,
    required this.color,
  });
}

class _ContextRow extends StatelessWidget {
  final _ContextItem item;

  const _ContextRow({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: item.color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(item.emoji, style: const TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: VennColors.textPrimary,
                ),
              ),
              if (item.topTag != null)
                Text(
                  item.topTag!,
                  style: TextStyle(fontSize: 11, color: item.color),
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              item.score.toStringAsFixed(1),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: item.color,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: 80,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: item.score / 5.0,
                  backgroundColor: VennColors.border,
                  valueColor: AlwaysStoppedAnimation(item.color),
                  minHeight: 4,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
