import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/rating_service.dart';
import '../theme/app_theme.dart';
import '../widgets/venn_avatar.dart';

class RateUserSheet extends StatefulWidget {
  final String targetUid;
  final String targetName;
  final String context;

  const RateUserSheet({
    super.key,
    required this.targetUid,
    required this.targetName,
    required this.context,
  });

  static Future<void> show(
    BuildContext context, {
    required String targetUid,
    required String targetName,
    required String ratingContext,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => RateUserSheet(
        targetUid: targetUid,
        targetName: targetName,
        context: ratingContext,
      ),
    );
  }

  @override
  State<RateUserSheet> createState() => _RateUserSheetState();
}

class _RateUserSheetState extends State<RateUserSheet> {
  final _ratingService = RatingService();
  int _stars = 0;
  final Set<String> _selectedTags = {};
  bool _loading = true;
  bool _submitting = false;
  bool _submitted = false;
  RatingEligibility? _eligibility;

  @override
  void initState() {
    super.initState();
    _checkEligibility();
  }

  Future<void> _checkEligibility() async {
    final eligibility =
        await _ratingService.checkEligibility(widget.targetUid);
    if (mounted) {
      setState(() {
        _eligibility = eligibility;
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_stars == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a star rating')),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _submitting = true);

    try {
      await _ratingService.submitRating(
        targetUid: widget.targetUid,
        stars: _stars,
        tags: _selectedTags.toList(),
        context: widget.context,
      );
      if (mounted) setState(() => _submitted = true);
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  List<String> get _availableTags =>
      _stars >= 3 ? kPositiveTags : kNegativeTags;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: VennColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).viewInsets.bottom + 40,
      ),
      child: _loading
          ? const SizedBox(
              height: 120,
              child: Center(
                child: CircularProgressIndicator(
                  color: AppTheme.green,
                  strokeWidth: 2,
                ),
              ),
            )
          : _submitted
              ? _buildSuccess()
              : _eligibility?.canRate == true
                  ? _buildRatingForm()
                  : _buildNotEligible(),
    );
  }

  // ── Success ────────────────────────────────────────────────────────────────

  Widget _buildSuccess() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 20),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [VennColors.green, VennColors.sky],
          ).createShader(bounds),
          child: const Icon(
            Icons.check_circle_rounded,
            size: 64,
            color: VennColors.onAccent,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Rating submitted!',
          style: GoogleFonts.bricolageGrotesque(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            color: VennColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Thank you for rating ${widget.targetName}.',
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 14),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // ── Not eligible ───────────────────────────────────────────────────────────

  Widget _buildNotEligible() {
    final e = _eligibility!;

    return Column(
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

        Row(
          children: [
            VennAvatar(name: widget.targetName, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Rate ${widget.targetName}',
                style: GoogleFonts.bricolageGrotesque(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: VennColors.textPrimary,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),

        Container(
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
              const Row(
                children: [
                  Icon(Icons.lock_outline_rounded,
                      color: AppTheme.textMuted, size: 16),
                  SizedBox(width: 8),
                  Text(
                    'Not yet available',
                    style: TextStyle(
                      color: VennColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                e.explanation,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),

              if (e.reason == RatingEligibilityReason.notEnoughMessages) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '${e.messageCount} messages',
                      style: const TextStyle(
                          color: AppTheme.textMuted, fontSize: 11),
                    ),
                    const Spacer(),
                    Text(
                      '${e.hasMatch || e.hasStoryReply || e.hasGroupInteraction ? 5 : 10} needed',
                      style: const TextStyle(
                          color: AppTheme.textMuted, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: e.progress,
                    backgroundColor: VennColors.border,
                    valueColor:
                        const AlwaysStoppedAnimation(AppTheme.green),
                    minHeight: 6,
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        const Text(
          'HOW TO UNLOCK RATING',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
            letterSpacing: 1,
          ),
        ),

        const SizedBox(height: 10),

        _UnlockItem(
          icon: '💬',
          text: 'Exchange 10 messages in chat',
          done: e.messageCount >= 10,
        ),
        const SizedBox(height: 6),
        _UnlockItem(
          icon: '❤️',
          text: 'Match + 5 messages',
          done: e.hasMatch && e.messageCount >= 5,
        ),
        const SizedBox(height: 6),
        _UnlockItem(
          icon: '📸',
          text: 'Reply to their story + 5 messages',
          done: e.hasStoryReply && e.messageCount >= 5,
        ),
        const SizedBox(height: 6),
        _UnlockItem(
          icon: '👥',
          text: 'Shared group interaction + 5 messages',
          done: e.hasGroupInteraction && e.messageCount >= 5,
        ),

        const SizedBox(height: 24),

        GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            width: double.infinity,
            height: 50,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: VennColors.border),
            ),
            child: const Center(
              child: Text(
                'Got it',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Rating form ────────────────────────────────────────────────────────────

  Widget _buildRatingForm() {
    return Column(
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

        Row(
          children: [
            VennAvatar(name: widget.targetName, size: 44),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rate ${widget.targetName}',
                  style: GoogleFonts.bricolageGrotesque(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: VennColors.textPrimary,
                  ),
                ),
                const Text(
                  'How was your experience?',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 28),

        // Stars
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(5, (i) {
              final starNum = i + 1;
              return GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _stars = starNum;
                    _selectedTags.clear();
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    child: Icon(
                      starNum <= _stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: starNum <= _stars
                          ? VennColors.sun
                          : AppTheme.textMuted,
                      size: starNum <= _stars ? 44 : 38,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),

        if (_stars > 0) ...[
          const SizedBox(height: 8),
          Center(
            child: Text(
              _starLabel(_stars),
              style: TextStyle(
                color: _stars >= 3
                    ? VennColors.leaf
                    : Colors.redAccent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 24),

          Text(
            _stars >= 3 ? 'What was great?' : 'What went wrong?',
            style: const TextStyle(
              color: VennColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _availableTags.map((tag) {
              final selected = _selectedTags.contains(tag);
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (selected) {
                      _selectedTags.remove(tag);
                    } else {
                      _selectedTags.add(tag);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.green.withOpacity(0.12)
                        : AppTheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected
                          ? AppTheme.green.withOpacity(0.6)
                          : VennColors.border,
                    ),
                  ),
                  child: Text(
                    tag,
                    style: TextStyle(
                      fontSize: 13,
                      color: selected ? VennColors.textPrimary : AppTheme.textMuted,
                      fontWeight: selected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 28),

          GestureDetector(
            onTap: _submitting ? null : _submit,
            child: Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [VennColors.green, VennColors.sky],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.green.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: VennColors.textPrimary,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Submit Rating',
                        style: TextStyle(
                          color: VennColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _starLabel(int stars) {
    switch (stars) {
      case 1:
        return '😬 Poor';
      case 2:
        return '😕 Below average';
      case 3:
        return '🙂 OK';
      case 4:
        return '😊 Good';
      case 5:
        return '🔥 Excellent';
      default:
        return '';
    }
  }
}

// ── Unlock item ───────────────────────────────────────────────────────────────

class _UnlockItem extends StatelessWidget {
  final String icon;
  final String text;
  final bool done;

  const _UnlockItem({
    required this.icon,
    required this.text,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(icon, style: const TextStyle(fontSize: 14)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: done ? VennColors.textPrimary : AppTheme.textMuted,
              fontWeight: done ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
        Icon(
          done ? Icons.check_circle_rounded : Icons.circle_outlined,
          color: done ? AppTheme.green : AppTheme.textMuted,
          size: 16,
        ),
      ],
    );
  }
}
