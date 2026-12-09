import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/intent_subscription_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';

/// Manage which intent categories you want to be notified about.
///
/// Each row is a category. Tapping the bell toggles a subscription
/// for that category in the current "city" (if set) — so a user can
/// say "ping me when a Startup intent opens in Dortmund".
class IntentSubscriptionsPage extends StatefulWidget {
  /// The user's current/preferred city — typically passed from the
  /// Groups page filter. If null, subscriptions are for "anywhere".
  final String? city;

  const IntentSubscriptionsPage({super.key, this.city});

  @override
  State<IntentSubscriptionsPage> createState() =>
      _IntentSubscriptionsPageState();
}

class _IntentSubscriptionsPageState extends State<IntentSubscriptionsPage> {
  final _service = IntentSubscriptionService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 24, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: VennColors.textPrimary,
                      size: 20,
                    ),
                  ),
                  Text(
                    'Notify me when…',
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                widget.city == null || widget.city!.isEmpty
                    ? 'Tap a bell to be notified anywhere a new intention is posted in that category.'
                    : 'You will be pinged when a new intention is posted in ${widget.city} for any category you turn on.',
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),

            Expanded(
              child: StreamBuilder<List<IntentSubscription>>(
                stream: _service.streamMine(),
                builder: (context, snap) {
                  final subs = snap.data ?? const [];
                  // Build a quick lookup keyed by (categoryId × city)
                  final subSet = subs.map((s) {
                    return '${s.categoryId}__${s.cityNormalized.isEmpty ? "_any" : s.cityNormalized}';
                  }).toSet();

                  final cityNormalized =
                      (widget.city ?? '').trim().toLowerCase();
                  final cityLabel =
                      widget.city == null || widget.city!.isEmpty
                          ? 'Anywhere'
                          : widget.city!;

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    itemCount: kIntentCategories.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final cat = kIntentCategories[i];
                      final key =
                          '${cat.id}__${cityNormalized.isEmpty ? "_any" : cityNormalized}';
                      final subscribed = subSet.contains(key);
                      return _CategoryRow(
                        category: cat,
                        subscribed: subscribed,
                        cityLabel: cityLabel,
                        onToggle: () async {
                          HapticFeedback.selectionClick();
                          if (subscribed) {
                            await _service.unsubscribe(
                              categoryId: cat.id,
                              city: widget.city,
                            );
                          } else {
                            await _service.subscribe(
                              categoryId: cat.id,
                              city: widget.city,
                            );
                          }
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final IntentCategory category;
  final bool subscribed;
  final String cityLabel;
  final VoidCallback onToggle;

  const _CategoryRow({
    required this.category,
    required this.subscribed,
    required this.cityLabel,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: subscribed
              ? AppTheme.green.withOpacity(0.08)
              : VennColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: subscribed
                ? AppTheme.green.withOpacity(0.5)
                : VennColors.border,
          ),
        ),
        child: Row(
          children: [
            Text(category.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.label,
                    style: const TextStyle(
                      color: VennColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'In $cityLabel',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              subscribed
                  ? Icons.notifications_active
                  : Icons.notifications_none,
              color: subscribed ? AppTheme.green : AppTheme.textMuted,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
