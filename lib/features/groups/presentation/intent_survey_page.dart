import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/intent_subscription_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';

/// First-launch survey: pick the categories you care about so the bell
/// badge starts firing on day one.
///
/// Trigger via [show] from HomeShell — it checks the prefs flag and only
/// runs the first time. Auto-detects the user's city via geocoding so
/// subscriptions are city-scoped without typing.
class IntentSurveyPage extends StatefulWidget {
  const IntentSurveyPage({super.key});

  static const _seenKey = 'venn_seen_intent_survey_v1';

  /// Show the survey if it hasn't been shown before. Returns the prefs key
  /// flag so callers can read/write it themselves if needed.
  static Future<void> showIfNeeded(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seenKey) == true) return;
    if (!context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const IntentSurveyPage(),
      ),
    );

    // Set the flag whether or not the user picked anything — we don't ask twice.
    await prefs.setBool(_seenKey, true);
  }

  @override
  State<IntentSurveyPage> createState() => _IntentSurveyPageState();
}

class _IntentSurveyPageState extends State<IntentSurveyPage> {
  final _subService = IntentSubscriptionService();
  final _locationService = LocationService();

  final _picked = <String>{};
  String? _city;
  bool _resolvingCity = true;
  bool _saving = false;

  static const _minPicks = 1; // user can finish with at least one

  @override
  void initState() {
    super.initState();
    _resolveCity();
  }

  Future<void> _resolveCity() async {
    try {
      final city = await _locationService.getCityForCurrentPosition();
      if (mounted) setState(() => _city = city);
    } catch (_) {}
    if (mounted) setState(() => _resolvingCity = false);
  }

  Future<void> _save() async {
    if (_picked.isEmpty) return;
    setState(() => _saving = true);
    try {
      for (final id in _picked) {
        await _subService.subscribe(categoryId: id, city: _city);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cityLabel = _resolvingCity
        ? 'finding your city…'
        : (_city == null || _city!.isEmpty ? 'anywhere' : _city!);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Skip',
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'What do you care about?',
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Pick a few. We'll let you know when someone starts "
                    'a plan like that in $cityLabel.',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: kIntentCategories.map((cat) {
                    final selected = _picked.contains(cat.id);
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (selected) {
                            _picked.remove(cat.id);
                          } else {
                            _picked.add(cat.id);
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? VennColors.green.withOpacity(0.16)
                              : VennColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? VennColors.green
                                : VennColors.border,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(cat.emoji,
                                style: const TextStyle(fontSize: 18)),
                            const SizedBox(width: 8),
                            Text(
                              cat.label,
                              style: TextStyle(
                                color: selected
                                    ? VennColors.green
                                    : VennColors.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (selected) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.check_circle,
                                color: VennColors.green,
                                size: 14,
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: GestureDetector(
                onTap: _picked.length < _minPicks || _saving ? null : _save,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: _picked.length >= _minPicks
                        ? const LinearGradient(
                            colors: [
                              VennColors.greenDeep,
                              VennColors.green,
                            ],
                          )
                        : null,
                    color: _picked.length >= _minPicks
                        ? null
                        : VennColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: _picked.length >= _minPicks
                        ? null
                        : Border.all(color: VennColors.border),
                  ),
                  child: Center(
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: VennColors.textPrimary,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            _picked.isEmpty
                                ? 'Pick at least one'
                                : 'Subscribe to ${_picked.length} '
                                    '${_picked.length == 1 ? "category" : "categories"}',
                            style: TextStyle(
                              color: _picked.length >= _minPicks
                                  ? VennColors.textPrimary
                                  : AppTheme.textMuted,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
