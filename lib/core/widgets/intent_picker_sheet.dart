import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_intent.dart';
import '../theme/app_theme.dart';
import '../theme/venn_colors.dart';

class IntentPickerSheet extends StatefulWidget {
  final List<String> selected;
  final Function(List<String>) onChanged;

  const IntentPickerSheet({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required List<String> selected,
    required Function(List<String>) onChanged,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => IntentPickerSheet(
        selected: selected,
        onChanged: onChanged,
      ),
    );
  }

  @override
  State<IntentPickerSheet> createState() => _IntentPickerSheetState();
}

class _IntentPickerSheetState extends State<IntentPickerSheet> {
  late List<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.selected);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0A1A0D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: VennColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          const SizedBox(height: 20),

          Text(
            'What are you open to?',
            style: GoogleFonts.bricolageGrotesque(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: VennColors.textPrimary,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Choose one or more. This shows on your profile.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),

          const SizedBox(height: 24),

          ...kAllIntents.map((intent) {
            final isSelected = _selected.contains(intent.intentName);

            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  if (isSelected) {
                    _selected.remove(intent.intentName);
                  } else {
                    _selected.add(intent.intentName);
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isSelected
                      ? intent.color.withOpacity(0.1)
                      : VennColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? intent.color.withOpacity(0.5)
                        : VennColors.border,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      intent.emoji,
                      style: const TextStyle(fontSize: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            intent.label,
                            style: const TextStyle(
                              color: VennColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            intent.description,
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected ? intent.color : Colors.transparent,
                        border: Border.all(
                          color: isSelected ? intent.color : VennColors.border,
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check_rounded,
                              color: VennColors.textPrimary,
                              size: 14,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 16),

          GestureDetector(
            onTap: () {
              widget.onChanged(_selected);
              Navigator.of(context).pop();
            },
            child: Container(
              width: double.infinity,
              height: 54,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [VennColors.greenDeep, VennColors.green],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: VennColors.green.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Center(
                child: Text(
                  'Save',
                  style: TextStyle(
                    color: VennColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
