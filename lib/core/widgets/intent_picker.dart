import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import 'package:flutter/services.dart';
import '../services/story_service.dart';
import '../theme/app_theme.dart';

class IntentPicker extends StatelessWidget {
  final String? selectedIntent;
  final ValueChanged<String?> onChanged;

  const IntentPicker({
    super.key,
    required this.selectedIntent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'INTENT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMuted,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              selectedIntent == null ? 'Optional' : 'Selected',
              style: TextStyle(
                fontSize: 11,
                color: selectedIntent == null
                    ? AppTheme.textMuted
                    : AppTheme.green,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (selectedIntent != null) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onChanged(null);
                },
                child: const Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 10),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kStoryIntents.map((intent) {
            final label = intent['label']!;
            final emoji = intent['emoji']!;
            final isSelected = selectedIntent == label;

            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(isSelected ? null : label);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.green.withOpacity(0.12)
                      : AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.green.withOpacity(0.6)
                        : VennColors.border,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppTheme.green.withOpacity(0.15),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected ? VennColors.textPrimary : AppTheme.textMuted,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
