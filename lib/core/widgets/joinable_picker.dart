import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import 'package:flutter/services.dart';
import '../services/story_service.dart';
import '../theme/app_theme.dart';

class JoinablePicker extends StatelessWidget {
  final StoryJoinable selected;
  final ValueChanged<StoryJoinable> onChanged;

  const JoinablePicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'INTERACTION',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
            letterSpacing: 1,
          ),
        ),

        const SizedBox(height: 10),

        ...StoryJoinable.values.map((option) {
          final info = kJoinableOptions[option]!;
          final isSelected = selected == option;
          final color = _color(option);

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(option);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withOpacity(0.08)
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? color.withOpacity(0.5)
                      : VennColors.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        info['emoji']!,
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          info['label']!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: VennColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          info['description']!,
                          style: TextStyle(
                            fontSize: 11,
                            color: isSelected ? color : AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),

                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? color : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? color : VennColors.border,
                        width: 2,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            color: VennColors.textPrimary,
                            size: 13,
                          )
                        : null,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
