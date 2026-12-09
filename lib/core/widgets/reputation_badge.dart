import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import '../theme/app_theme.dart';

class ReputationBadge extends StatelessWidget {
  final double score;
  final int count;
  final bool compact;

  const ReputationBadge({
    super.key,
    required this.score,
    required this.count,
    this.compact = false,
  });

  Color _scoreColor() {
    if (score >= 4.5) return VennColors.leaf;
    if (score >= 3.5) return VennColors.sun;
    if (score >= 2.5) return Colors.orange;
    if (score > 0) return Colors.redAccent;
    return AppTheme.textMuted;
  }

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: VennColors.border),
        ),
        child: const Text(
          'No ratings yet',
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 11,
          ),
        ),
      );
    }

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.star_rounded,
            color: _scoreColor(),
            size: 14,
          ),
          const SizedBox(width: 3),
          Text(
            score.toStringAsFixed(1),
            style: TextStyle(
              color: _scoreColor(),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _scoreColor().withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _scoreColor().withOpacity(0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.star_rounded,
            color: _scoreColor(),
            size: 16,
          ),
          const SizedBox(width: 5),
          Text(
            score.toStringAsFixed(1),
            style: TextStyle(
              color: _scoreColor(),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '($count)',
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
