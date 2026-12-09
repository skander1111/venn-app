import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  final _subscriptionService = SubscriptionService();
  int _selectedPlan = 0;
  bool _loading = false;
  bool _restoring = false;
  List<ProductDetails> _products = [];

  static const _features = [
    {
      'icon': Icons.done_all_rounded,
      'color': VennColors.teal,
      'title': 'Read receipts',
      'desc': 'See when your messages are read',
    },
    {
      'icon': Icons.remove_red_eye_rounded,
      'color': VennColors.gold,
      'title': 'Story analytics',
      'desc': 'See who viewed your stories',
    },
    {
      'icon': Icons.rocket_launch_rounded,
      'color': VennColors.lime,
      'title': 'Boost on map',
      'desc': 'Be seen first by nearby people',
    },
    {
      'icon': Icons.shield_rounded,
      'color': VennColors.green,
      'title': 'Hide reputation',
      'desc': 'Keep your score private',
    },
    {
      'icon': Icons.tune_rounded,
      'color': VennColors.greenBright,
      'title': 'Advanced filters',
      'desc': 'Filter by shared interests',
    },
    {
      'icon': Icons.verified_rounded,
      'color': VennColors.teal,
      'title': 'Verified badge',
      'desc': 'Show authenticity on your profile',
    },
  ];

  @override
  void initState() {
    super.initState();
    _subscriptionService.startListening(
      onSuccess: () {
        if (!mounted) return;
        setState(() => _loading = false);
        HapticFeedback.heavyImpact();
        _snack('Premium activated!');
        Navigator.of(context).pop(true);
      },
      onError: (msg) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _restoring = false;
        });
        if (msg != 'Purchase cancelled') _snack('Error: $msg');
      },
      onLoading: () => setState(() => _loading = true),
    );
    _loadProducts();
  }

  @override
  void dispose() {
    _subscriptionService.stopListening();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    final products = await _subscriptionService.getProducts();
    // Order: monthly first, yearly second
    products.sort((a, b) {
      if (a.id == SubscriptionTier.monthly.productId) return -1;
      if (b.id == SubscriptionTier.monthly.productId) return 1;
      return 0;
    });
    if (mounted) setState(() => _products = products);
  }

  Future<void> _activate() async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      final tier = SubscriptionTier.all[_selectedPlan];
      final product =
          _products.where((p) => p.id == tier.productId).firstOrNull;
      if (product == null) {
        throw Exception(
          'This product is not yet available. Make sure Google Play is set '
          'up and the subscription is activated in Play Console.',
        );
      }
      await _subscriptionService.buy(product);
      // Result handled by purchase listener.
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('Error: $e');
    }
  }

  Future<void> _restore() async {
    HapticFeedback.lightImpact();
    setState(() => _restoring = true);
    try {
      await _subscriptionService.restorePurchases();
      // The purchase stream listener will handle restored entitlements.
      // Add a small delay before clearing state in case nothing fires.
      await Future.delayed(const Duration(seconds: 2));
    } catch (e) {
      _snack('Restore failed: $e');
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  Future<void> _openPlayManageSubs() async {
    // Deeplink to Play's manage-subscriptions screen for our app.
    final uri = Uri.parse(
      'https://play.google.com/store/account/subscriptions'
      '?package=${SubscriptionService.kPackageName}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _snack('Could not open Play Store');
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppTheme.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Ambient glow — uses the new sage palette
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VennColors.green.withOpacity(0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            left: -40,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VennColors.gold.withOpacity(0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
              child: StreamBuilder<bool>(
                stream: _subscriptionService.streamIsPremium(),
                builder: (context, snap) {
                  final isPremium = snap.data == true;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _BackButton(
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(height: 28),
                      _CrownIcon(),
                      const SizedBox(height: 20),
                      Center(
                        child: Text(
                          'Venn Premium',
                          style: GoogleFonts.cormorantGaramond(
                            fontSize: 36,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          isPremium
                              ? 'You are Premium · enjoy everything Venn'
                              : 'Unlock everything. Connect deeper.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      if (isPremium)
                        _PremiumActiveCard(
                          onManage: _openPlayManageSubs,
                        ),
                      if (!isPremium) ...[
                        // Features
                        ..._features.map((f) => _FeatureRow(feature: f)),
                        const SizedBox(height: 32),
                        // Plan selector
                        _PlanSelector(
                          tiers: SubscriptionTier.all,
                          products: _products,
                          selected: _selectedPlan,
                          onSelect: (i) {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedPlan = i);
                          },
                        ),
                        const SizedBox(height: 28),
                        _CtaButton(
                          loading: _loading,
                          label:
                              'Get ${SubscriptionTier.all[_selectedPlan].label}',
                          onTap: _loading ? null : _activate,
                        ),
                        const SizedBox(height: 14),
                        _RestoreButton(
                          loading: _restoring,
                          onTap: _restoring ? null : _restore,
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            'Cancel anytime · Secure payment via Google Play',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.25),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;
  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: VennColors.border),
        ),
        child: const Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 16,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _CrownIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [VennColors.gold, VennColors.goldSoft],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: VennColors.gold.withOpacity(0.35),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Icon(
          Icons.workspace_premium_rounded,
          color: Colors.white,
          size: 36,
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final Map<String, dynamic> feature;
  const _FeatureRow({required this.feature});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: (feature['color'] as Color).withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              feature['icon'] as IconData,
              color: feature['color'] as Color,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature['title'] as String,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  feature['desc'] as String,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.check_circle_rounded,
            color: VennColors.green,
            size: 18,
          ),
        ],
      ),
    );
  }
}

class _PlanSelector extends StatelessWidget {
  final List<SubscriptionTier> tiers;
  final List<ProductDetails> products;
  final int selected;
  final ValueChanged<int> onSelect;

  const _PlanSelector({
    required this.tiers,
    required this.products,
    required this.selected,
    required this.onSelect,
  });

  String _priceFor(SubscriptionTier tier) {
    final p = products.where((p) => p.id == tier.productId).firstOrNull;
    return p?.price ?? tier.fallbackPrice;
  }

  bool _isLive(SubscriptionTier tier) =>
      products.any((p) => p.id == tier.productId);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(tiers.length, (i) {
        final tier = tiers[i];
        final isSelected = selected == i;
        final live = _isLive(tier);
        return Expanded(
          child: GestureDetector(
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: EdgeInsets.only(right: i < tiers.length - 1 ? 8 : 0),
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: isSelected
                    ? VennColors.green.withOpacity(0.12)
                    : AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? VennColors.green.withOpacity(0.5)
                      : VennColors.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                children: [
                  if (tier.highlight)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: VennColors.gold,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'BEST VALUE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  Text(
                    tier.label,
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : AppTheme.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _priceFor(tier),
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.textMuted,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tier.tagline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 9,
                    ),
                  ),
                  if (!live) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Loading…',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.3),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _CtaButton extends StatelessWidget {
  final bool loading;
  final String label;
  final VoidCallback? onTap;

  const _CtaButton({
    required this.loading,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [VennColors.greenDeep, VennColors.green],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: VennColors.green.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}

class _RestoreButton extends StatelessWidget {
  final bool loading;
  final VoidCallback? onTap;

  const _RestoreButton({required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: onTap,
        icon: loading
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  color: AppTheme.textMuted,
                  strokeWidth: 2,
                ),
              )
            : const Icon(
                Icons.restore_rounded,
                color: AppTheme.textMuted,
                size: 16,
              ),
        label: const Text(
          'Restore purchases',
          style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
        ),
      ),
    );
  }
}

class _PremiumActiveCard extends StatelessWidget {
  final VoidCallback onManage;
  const _PremiumActiveCard({required this.onManage});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Column(
      children: [
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: uid == null
              ? const Stream.empty()
              : FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .snapshots(),
          builder: (context, snap) {
            final expiry =
                snap.data?.data()?['premiumExpiry'] as Timestamp?;
            final productId =
                snap.data?.data()?['premiumProductId'] as String?;
            final tier = SubscriptionTier.all
                .where((t) => t.productId == productId)
                .firstOrNull;

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    VennColors.gold.withOpacity(0.14),
                    VennColors.greenDeep.withOpacity(0.10),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: VennColors.gold.withOpacity(0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle,
                          color: VennColors.green, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        tier == null
                            ? 'Premium active'
                            : 'Premium · ${tier.label}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    expiry == null
                        ? 'Auto-renewing through Google Play.'
                        : 'Renews ${_fmtDate(expiry.toDate())}.',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        ..._PremiumPageState._features.map((f) => _FeatureRow(feature: f)),
        const SizedBox(height: 24),
        GestureDetector(
          onTap: onManage,
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: VennColors.border),
            ),
            child: const Center(
              child: Text(
                'Manage subscription',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _fmtDate(DateTime d) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}
