import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_theme.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  final _service = SubscriptionService();
  List<ProductDetails> _products = [];
  bool _loading = true;
  bool _purchasing = false;
  String? _errorMessage;

  // Promo code
  final _codeController = TextEditingController();
  bool _redeemingCode = false;
  String? _codeError;
  bool _codeSuccess = false;

  @override
  void initState() {
    super.initState();
    _service.startListening(
      onSuccess: _onPurchaseSuccess,
      onError: _onPurchaseError,
      onLoading: () => setState(() => _purchasing = true),
    );
    _loadProducts();
  }

  @override
  void dispose() {
    _service.stopListening();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _redeemCode() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) return;
    setState(() { _redeemingCode = true; _codeError = null; _codeSuccess = false; });
    final error = await _service.redeemPromoCode(code);
    if (!mounted) return;
    if (error == null) {
      HapticFeedback.heavyImpact();
      setState(() { _redeemingCode = false; _codeSuccess = true; });
    } else {
      setState(() { _redeemingCode = false; _codeError = error; });
    }
  }

  Future<void> _loadProducts() async {
    final products = await _service.getProducts();
    // Sort: monthly first
    products.sort((a, b) => a.id.contains('monthly') ? -1 : 1);
    if (mounted) setState(() { _products = products; _loading = false; });
  }

  void _onPurchaseSuccess() {
    if (!mounted) return;
    setState(() => _purchasing = false);
    HapticFeedback.heavyImpact();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppTheme.green.withOpacity(0.5)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.green.withOpacity(0.2),
                blurRadius: 40,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.green, const Color(0xFF4CC9F0)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(Icons.verified_rounded,
                    color: Colors.white, size: 36),
              ),
              const SizedBox(height: 20),
              Text(
                'Welcome to Premium!',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'You now have 30 swipes/day and full access to all premium features.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 28),
              GestureDetector(
                onTap: () {
                  Navigator.of(context).pop(); // close dialog
                  Navigator.of(context).pop(); // close subscription page
                },
                child: Container(
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppTheme.green, const Color(0xFF4CC9F0)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.green.withOpacity(0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'Start Swiping',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onPurchaseError(String message) {
    if (!mounted) return;
    setState(() { _purchasing = false; _errorMessage = message; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // Ambient glow
          Positioned(
            top: -120,
            right: -80,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.rose.withOpacity(0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -60,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.green.withOpacity(0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 24, 0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_rounded,
                            color: Colors.white, size: 20),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Text(
                        'Premium',
                        style: GoogleFonts.cormorantGaramond(
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Hero banner
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF1A0A14),
                                Color(0xFF2D1020),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: AppTheme.rose.withOpacity(0.4),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.rose.withOpacity(0.1),
                                blurRadius: 32,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              ShaderMask(
                                shaderCallback: (bounds) =>
                                    const LinearGradient(
                                  colors: [
                                    Color(0xFFE8426A),
                                    Color(0xFF9B1D6A)
                                  ],
                                ).createShader(bounds),
                                child: const Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 64,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Venn Premium',
                                style: GoogleFonts.cormorantGaramond(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Connect more. Miss nothing.',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 15,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Feature list
                        Text(
                          'What you get',
                          style: GoogleFonts.cormorantGaramond(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _FeatureRow(
                          icon: Icons.swipe_rounded,
                          color: AppTheme.rose,
                          title: '30 swipes per day',
                          subtitle: 'Free users get 10 — triple your chances',
                        ),
                        _FeatureRow(
                          icon: Icons.verified_rounded,
                          color: const Color(0xFF4CC9F0),
                          title: 'Verified badge',
                          subtitle: 'Stand out with a premium profile badge',
                        ),
                        _FeatureRow(
                          icon: Icons.visibility_rounded,
                          color: AppTheme.green,
                          title: 'See who liked you',
                          subtitle: 'Skip the guessing — match instantly',
                        ),
                        _FeatureRow(
                          icon: Icons.replay_rounded,
                          color: const Color(0xFFFF9F1C),
                          title: 'Undo last pass',
                          subtitle:
                              'Changed your mind? Get them back',
                        ),

                        const SizedBox(height: 28),

                        // Error
                        if (_errorMessage != null)
                          Container(
                            padding: const EdgeInsets.all(14),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: Colors.red.withOpacity(0.3)),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 13,
                              ),
                            ),
                          ),

                        // Product buttons
                        if (_loading)
                          const Center(
                            child: CircularProgressIndicator(
                              color: AppTheme.rose,
                              strokeWidth: 2,
                            ),
                          )
                        else if (_products.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(16),
                              border:
                                  Border.all(color: const Color(0xFF2A2A45)),
                            ),
                            child: const Text(
                              'Subscriptions unavailable — make sure you are signed into Google Play.',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                                height: 1.5,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        else
                          Column(
                            children: [
                              ..._products.map((product) => Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: 12),
                                    child: _ProductCard(
                                      product: product,
                                      purchasing: _purchasing,
                                      onBuy: () async {
                                        setState(() {
                                          _errorMessage = null;
                                          _purchasing = true;
                                        });
                                        HapticFeedback.mediumImpact();
                                        try {
                                          await _service.buy(product);
                                        } catch (e) {
                                          if (mounted) {
                                            setState(() {
                                              _purchasing = false;
                                              _errorMessage = e.toString();
                                            });
                                          }
                                        }
                                      },
                                    ),
                                  )),
                            ],
                          ),

                        const SizedBox(height: 24),

                        // Promo code section
                        Text(
                          'Have a promo code?',
                          style: GoogleFonts.cormorantGaramond(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_codeSuccess)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.green.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppTheme.green.withOpacity(0.4)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.check_circle_rounded,
                                    color: AppTheme.green, size: 22),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'Code redeemed! You now have 1 month of Premium.',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _codeController,
                                  textCapitalization: TextCapitalization.characters,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    letterSpacing: 1.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'ENTER CODE',
                                    hintStyle: TextStyle(
                                      color: AppTheme.textMuted,
                                      fontSize: 13,
                                      letterSpacing: 1,
                                    ),
                                    filled: true,
                                    fillColor: AppTheme.surface,
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 14),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                          color: const Color(0xFF2A2A45)),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(
                                          color: Color(0xFF2A2A45)),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                          color: AppTheme.rose.withOpacity(0.6)),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: _redeemingCode ? null : _redeemCode,
                                child: Container(
                                  height: 48,
                                  padding: const EdgeInsets.symmetric(horizontal: 18),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [AppTheme.rose, const Color(0xFF9B1D6A)],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppTheme.rose.withOpacity(0.3),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: _redeemingCode
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Center(
                                          child: Text(
                                            'Redeem',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                          if (_codeError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _codeError!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],

                        const SizedBox(height: 24),

                        // Restore
                        Center(
                          child: GestureDetector(
                            onTap: () async {
                              setState(() => _purchasing = true);
                              await _service.restorePurchases();
                              if (mounted) {
                                setState(() => _purchasing = false);
                              }
                            },
                            child: const Text(
                              'Restore purchases',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                                decoration: TextDecoration.underline,
                                decorationColor: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),
                        const Center(
                          child: Text(
                            'Subscriptions auto-renew monthly/yearly.\nCancel anytime in Google Play.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 11,
                              height: 1.6,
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

          if (_purchasing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(
                  color: AppTheme.rose,
                  strokeWidth: 2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _FeatureRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: color.withOpacity(0.25)),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.check_circle_rounded, color: color, size: 18),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final ProductDetails product;
  final bool purchasing;
  final VoidCallback onBuy;

  const _ProductCard({
    required this.product,
    required this.purchasing,
    required this.onBuy,
  });

  bool get isMonthly => product.id.contains('monthly');

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: purchasing ? null : onBuy,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: isMonthly
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1A0A14), Color(0xFF2D1020)],
                )
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0A1A14), Color(0xFF0D2018)],
                ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isMonthly
                ? AppTheme.rose.withOpacity(0.5)
                : AppTheme.green.withOpacity(0.5),
            width: isMonthly ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (isMonthly ? AppTheme.rose : AppTheme.green)
                  .withOpacity(0.08),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        isMonthly ? 'Monthly' : 'Yearly',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!isMonthly) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [AppTheme.green, const Color(0xFF4CC9F0)],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'BEST VALUE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.description.isNotEmpty
                        ? product.description
                        : (isMonthly
                            ? 'Cancel anytime'
                            : 'Save vs monthly'),
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  product.price,
                  style: TextStyle(
                    color: isMonthly ? AppTheme.rose : AppTheme.green,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  isMonthly ? '/month' : '/year',
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
