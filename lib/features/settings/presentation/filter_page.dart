import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/filter_service.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../premium/presentation/premium_page.dart';

class FilterPage extends StatefulWidget {
  const FilterPage({super.key});

  @override
  State<FilterPage> createState() => _FilterPageState();
}

class _FilterPageState extends State<FilterPage> {
  final _filterService = FilterService();
  final _subscriptionService = SubscriptionService();
  DiscoveryFilter _filter = const DiscoveryFilter();
  bool _loading = true;
  bool _saving = false;
  bool _isPremium = false;

  @override
  void initState() {
    super.initState();
    _loadFilter();
    _subscriptionService.isPremium().then((p) {
      if (mounted) setState(() => _isPremium = p);
    });
  }

  Future<void> _loadFilter() async {
    final filter = await _filterService.loadFilter();
    if (mounted) {
      setState(() {
        _filter = filter;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _filterService.saveFilter(_filter);
      if (!mounted) return;
      Navigator.of(context).pop(_filter);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _reset() {
    HapticFeedback.lightImpact();
    setState(() => _filter = const DiscoveryFilter());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  Text(
                    'Filters',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _reset,
                    child: const Text(
                      'Reset',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            if (_loading)
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.green,
                    strokeWidth: 2,
                  ),
                ),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AGE RANGE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: const Color(0xFF1E3A50)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${_filter.minAge} years',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${_filter.maxAge} years',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            RangeSlider(
                              values: RangeValues(
                                _filter.minAge.toDouble(),
                                _filter.maxAge.toDouble(),
                              ),
                              min: 18,
                              max: 65,
                              divisions: 47,
                              activeColor: AppTheme.green,
                              inactiveColor: const Color(0xFF1E3A50),
                              onChanged: (values) {
                                setState(() {
                                  _filter = _filter.copyWith(
                                    minAge: values.start.toInt(),
                                    maxAge: values.end.toInt(),
                                  );
                                });
                              },
                            ),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  '18',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  'Range: ${_filter.minAge}–${_filter.maxAge}',
                                  style: const TextStyle(
                                    color: AppTheme.green,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Text(
                                  '65',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 28),

                      Row(
                        children: [
                          const Text(
                            'INTERESTS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMuted,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (_isPremium)
                            Text(
                              _filter.interests.isEmpty
                                  ? 'All'
                                  : '${_filter.interests.length} selected',
                              style: TextStyle(
                                fontSize: 11,
                                color: _filter.interests.isEmpty
                                    ? AppTheme.textMuted
                                    : AppTheme.green,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF4C430).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.workspace_premium_rounded,
                                    color: Color(0xFFF4C430),
                                    size: 11,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Premium',
                                    style: TextStyle(
                                      color: Color(0xFFF4C430),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Show people who share at least one interest',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),

                      const SizedBox(height: 14),

                      if (!_isPremium)
                        GestureDetector(
                          onTap: () async {
                            final result = await Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) => const PremiumPage(),
                              ),
                            );
                            if (result == true) {
                              final p = await _subscriptionService.isPremium();
                              if (mounted) setState(() => _isPremium = p);
                            }
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFF4C430).withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.lock_rounded,
                                  color: Color(0xFFF4C430),
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                const Text(
                                  'Unlock interest filters with Premium',
                                  style: TextStyle(
                                    color: Color(0xFFF4C430),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: kAllInterests.map((interest) {
                          final selected =
                              _filter.interests.contains(interest);
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              final list = List<String>.from(
                                  _filter.interests);
                              if (selected) {
                                list.remove(interest);
                              } else {
                                list.add(interest);
                              }
                              setState(() {
                                _filter =
                                    _filter.copyWith(interests: list);
                              });
                            },
                            child: AnimatedContainer(
                              duration:
                                  const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppTheme.green.withOpacity(0.12)
                                    : AppTheme.surface,
                                borderRadius:
                                    BorderRadius.circular(20),
                                border: Border.all(
                                  color: selected
                                      ? AppTheme.green.withOpacity(0.6)
                                      : const Color(0xFF1E3A50),
                                ),
                              ),
                              child: Text(
                                interest,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: selected
                                      ? Colors.white
                                      : AppTheme.textMuted,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 32),

                      GestureDetector(
                        onTap: _saving ? null : _save,
                        child: Container(
                          width: double.infinity,
                          height: 54,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF06D6A0),
                                Color(0xFF4CC9F0),
                              ],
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
                            child: _saving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Apply Filters',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
