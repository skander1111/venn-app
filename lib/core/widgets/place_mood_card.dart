import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import '../services/places_service.dart';
import '../services/story_service.dart';
import '../theme/app_theme.dart';

class PlaceMoodCard extends StatelessWidget {
  final PlaceActivity activity;
  final String placeName;

  const PlaceMoodCard({
    super.key,
    required this.activity,
    required this.placeName,
  });

  @override
  Widget build(BuildContext context) {
    if (!activity.isActive) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VennColors.border),
        ),
        child: const Row(
          children: [
            Text('😴', style: TextStyle(fontSize: 20)),
            SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quiet right now',
                  style: TextStyle(
                    color: VennColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Be the first to post a story here',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final mood  = activity.mood;
    final color = mood.color;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.4)),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.08),
            blurRadius: 16,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mood label + pulse dot + LIVE badge
          Row(
            children: [
              _PulseDot(color: color),
              const SizedBox(width: 8),
              Text(
                mood.emoji,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(width: 6),
              Text(
                mood.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              const Spacer(),
              Text(
                'Live',
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),

          // Mood description
          Text(
            mood.description,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted,
            ),
          ),

          const SizedBox(height: 14),

          // Stats row
          Row(
            children: [
              _StatItem(
                emoji: '📖',
                value: '${activity.storyCount}',
                label: 'stories',
                color: color,
              ),
              const SizedBox(width: 16),
              _StatItem(
                emoji: '💬',
                value: '${activity.openConversations}',
                label: 'open to reply',
                color: AppTheme.blue,
              ),
              if (activity.dominantIntent != null) ...[
                const SizedBox(width: 16),
                _StatItem(
                  emoji: _intentEmoji(activity.dominantIntent!),
                  value: activity.dominantIntent!,
                  label: 'main vibe',
                  color: AppTheme.green,
                ),
              ],
            ],
          ),

          // Intent breakdown (only when 2+ different intents)
          if (activity.intentCounts.length > 1) ...[
            const SizedBox(height: 14),
            const Divider(color: VennColors.border, height: 1),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: (activity.intentCounts.entries.toList()
                    ..sort((a, b) => b.value.compareTo(a.value)))
                  .take(4)
                  .map((entry) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.green.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.green.withOpacity(0.2),
                          ),
                        ),
                        child: Text(
                          '${_intentEmoji(entry.key)} ${entry.key} · ${entry.value}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  String _intentEmoji(String intent) {
    final match = kStoryIntents.firstWhere(
      (i) => i['label'] == intent,
      orElse: () => {'emoji': '✨'},
    );
    return match['emoji']!;
  }
}

// ── Animated pulse dot ────────────────────────────────────────────────────────

class _PulseDot extends StatefulWidget {
  final Color color;
  const _PulseDot({required this.color});

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color,
          boxShadow: [
            BoxShadow(
              color: widget.color.withOpacity(0.5),
              blurRadius: 6,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Stat item ─────────────────────────────────────────────────────────────────

class _StatItem extends StatelessWidget {
  final String emoji;
  final String value;
  final String label;
  final Color color;

  const _StatItem({
    required this.emoji,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }
}
