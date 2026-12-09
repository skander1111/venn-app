import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/venn_colors.dart';

/// Conversation starters for people who find the first message hard.
/// Tapping one hands the text back to the caller (usually to prefill the
/// message box) — the user can still edit it before sending.
class IcebreakerSheet extends StatefulWidget {
  final String? planTitle;
  final String? placeName;

  const IcebreakerSheet({super.key, this.planTitle, this.placeName});

  static Future<String?> show(
    BuildContext context, {
    String? planTitle,
    String? placeName,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          IcebreakerSheet(planTitle: planTitle, placeName: placeName),
    );
  }

  @override
  State<IcebreakerSheet> createState() => _IcebreakerSheetState();
}

class _IcebreakerSheetState extends State<IcebreakerSheet> {
  int _tab = 0;
  static const _tips = [
    'Ask a question — people love answering more than reading.',
    'Mention something about the place or the plan.',
    "It's okay to say you're nervous. Most people are too.",
  ];
  late final String _tip = _tips[math.Random().nextInt(_tips.length)];

  List<_IcebreakerGroup> get _groups {
    final place = widget.placeName?.trim().isNotEmpty == true
        ? widget.placeName!.trim()
        : 'the spot';
    return [
      _IcebreakerGroup('👋', 'Say hi', [
        'Hey everyone! Really looking forward to this 🙌',
        "Hi! First time doing something like this — what about you all?",
        "Hey! I'm in. How will we recognise each other at $place?",
        "Hello! Quick intro: what's one thing you're into lately?",
      ]),
      _IcebreakerGroup('📍', 'Plan it', [
        "Should we meet right at $place or somewhere close by?",
        "I'll wear something orange so you can spot me 🧡",
        'Is anyone coming from the city centre? We could go together.',
        "What's the plan if it rains?",
        "I might be 5 minutes late — I'll text here.",
      ]),
      _IcebreakerGroup('💬', 'Get to know', [
        "What's the best thing you did this month?",
        'Are you from here or new in town?',
        "What's a place around here everyone should try once?",
        "What made you join this plan?",
        "Best spot in town for food after?",
      ]),
      _IcebreakerGroup('🌱', 'Feeling shy?', [
        "Honestly a bit nervous, but excited. Anyone else? 😅",
        "I'm more of a listener — happy to just come along!",
        "Not great at small talk, but great at showing up 😄",
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    final group = groups[_tab];

    return Container(
      decoration: const BoxDecoration(
        color: VennColors.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).padding.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: VennColors.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Break the ice', style: VennType.display(size: 26)),
          const SizedBox(height: 4),
          Text(
            'Tap one to drop it in the chat. You can edit it first.',
            style: VennType.body(size: 14, color: VennColors.textMuted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: groups.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final active = i == _tab;
                return GestureDetector(
                  onTap: () => setState(() => _tab = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? VennColors.ink : VennColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: active ? VennColors.ink : VennColors.border,
                      ),
                    ),
                    child: Text(
                      '${groups[i].emoji}  ${groups[i].label}',
                      style: VennType.body(
                        size: 14,
                        weight: FontWeight.w600,
                        color: active ? VennColors.cream : VennColors.ink,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          ...group.lines.map(
            (line) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: VennColors.surface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).pop(line),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: VennColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(line,
                              style: VennType.body(size: 15, height: 1.35)),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.north_east_rounded,
                            size: 18, color: VennColors.orange),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VennColors.sunTint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _tip,
                    style: VennType.body(
                        size: 13.5, color: VennColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IcebreakerGroup {
  final String emoji;
  final String label;
  final List<String> lines;
  const _IcebreakerGroup(this.emoji, this.label, this.lines);
}
