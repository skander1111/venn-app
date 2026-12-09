import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import 'package:flutter/services.dart';
import '../services/story_service.dart';
import '../theme/app_theme.dart';

class VisibilityPicker extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;

  const VisibilityPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: kVisibilityOptions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final opt = kVisibilityOptions[i];
          final isSelected = selected == opt['value'];
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(opt['value']!);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.rose.withOpacity(0.15)
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isSelected
                      ? AppTheme.rose.withOpacity(0.6)
                      : VennColors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(opt['emoji']!, style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 6),
                  Text(
                    opt['label']!,
                    style: TextStyle(
                      fontSize: 13,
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
        },
      ),
    );
  }
}
