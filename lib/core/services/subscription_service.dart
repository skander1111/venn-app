import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

// ──────────────────────────────────────────────────────────────────────────────
// VENN PREMIUM — DEPLOY CHECKLIST
// ──────────────────────────────────────────────────────────────────────────────
//
// Real prices live in Google Play Console, not in this file. The values below
// are *fallback display* labels shown while we're loading from Play. To make
// premium actually billable, configure both items in Play Console.
//
// 1. Play Console → All apps → Venn → Monetize → Subscriptions → Create.
//
//    Monthly:
//      Product ID:    venn_premium_monthly       (must match SubscriptionTier.monthly.productId)
//      Name:          Venn Premium (Monthly)
//      Base plan:     monthly auto-renewing
//      Price:         €6.99 / month
//      Free trial:    7 days (recommended)
//
//    Yearly:
//      Product ID:    venn_premium_yearly        (must match SubscriptionTier.yearly.productId)
//      Name:          Venn Premium (Yearly)
//      Base plan:     yearly auto-renewing
//      Price:         €49.99 / year   (≈ €4.16 / month — ~40 % off)
//      Free trial:    7 days
//
// 2. Activate both subscriptions (top-right "Activate") — without this they
//    don't appear on real devices.
//
// 3. Play Console → Setup → API access → Link your Google Cloud project →
//    add the *App Engine default service account* as a Play user with role
//    "Finance" (read-only is enough for purchases.subscriptions.get).
//    `verifyPlayPurchase` (functions/index.js) calls that API and will fail
//    with `permission denied` until this is done.
//
// 4. Upload at least one signed Internal-track build of the app — IAP only
//    works on builds installed *via Play* (Internal testing track is fine).
//
// 5. Add testers to the Internal testing track (Play Console → Testing →
//    Internal testing → Manage testers). Their Google accounts will be billed
//    test prices, not real money.
//
// 6. Make sure `firebase deploy --only functions` was run after any change to
//    `verifyPlayPurchase`.
//
// Quick local test on a real device:
//   - Install the app from the Internal-test link
//   - Sign in with a test-list Google account
//   - Open Premium page → tap a plan → Play sheet should open with €6.99 / €49.99
//
// ──────────────────────────────────────────────────────────────────────────────

/// One subscription option. Add tiers here, also add them to Play Console
/// with the exact same `productId`. The `fallbackPrice` is what shows in
/// the UI before Play returns localized prices (or if Play is unavailable).
class SubscriptionTier {
  final String productId;
  final String label;
  final String tagline;
  final String fallbackPrice;
  final bool highlight;

  const SubscriptionTier({
    required this.productId,
    required this.label,
    required this.tagline,
    required this.fallbackPrice,
    this.highlight = false,
  });

  static const monthly = SubscriptionTier(
    productId: 'venn_premium_monthly',
    label: 'Monthly',
    tagline: 'per month',
    fallbackPrice: '€6.99',
  );

  static const yearly = SubscriptionTier(
    productId: 'venn_premium_yearly',
    label: 'Yearly',
    tagline: '~40% off · €4.16/mo',
    fallbackPrice: '€49.99',
    highlight: true,
  );

  static const all = <SubscriptionTier>[monthly, yearly];
}

class SubscriptionService {
  // Backwards-compat aliases for the rest of the codebase.
  static const String kMonthlyId = 'venn_premium_monthly';
  static const String kYearlyId = 'venn_premium_yearly';
  static const String kPackageName = 'com.venn.app';

  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _iap = InAppPurchase.instance;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  String get _uid => _auth.currentUser?.uid ?? '';

  // ── Purchase listener ─────────────────────────────────────────────────────

  void startListening({
    required void Function() onSuccess,
    required void Function(String message) onError,
    required void Function() onLoading,
  }) {
    _purchaseSub?.cancel();
    _purchaseSub = _iap.purchaseStream.listen((purchases) async {
      for (final purchase in purchases) {
        if (purchase.status == PurchaseStatus.pending) {
          onLoading();
        } else if (purchase.status == PurchaseStatus.purchased ||
            purchase.status == PurchaseStatus.restored) {
          onLoading();
          try {
            await _verifyWithServer(purchase);
            await _iap.completePurchase(purchase);
            onSuccess();
          } catch (e) {
            onError(e.toString());
          }
        } else if (purchase.status == PurchaseStatus.error) {
          onError(purchase.error?.message ?? 'Purchase failed');
        } else if (purchase.status == PurchaseStatus.canceled) {
          onError('Purchase cancelled');
        }
      }
    });
  }

  void stopListening() {
    _purchaseSub?.cancel();
    _purchaseSub = null;
  }

  // ── Product details ───────────────────────────────────────────────────────

  Future<List<ProductDetails>> getProducts() async {
    final available = await _iap.isAvailable();
    if (!available) return [];
    final response =
        await _iap.queryProductDetails({kMonthlyId, kYearlyId});
    return response.productDetails;
  }

  // ── Initiate purchase ─────────────────────────────────────────────────────

  Future<void> buy(ProductDetails product) async {
    final param = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: param);
  }

  // ── Restore purchases ─────────────────────────────────────────────────────

  Future<void> restorePurchases() async {
    await _iap.restorePurchases();
  }

  // ── Server-side verification via Cloud Function ───────────────────────────

  Future<void> _verifyWithServer(PurchaseDetails purchase) async {
    if (_uid.isEmpty) throw Exception('Not logged in');
    final callable =
        FirebaseFunctions.instance.httpsCallable('verifyPlayPurchase');
    final result = await callable.call({
      'purchaseToken': purchase.verificationData.serverVerificationData,
      'productId': purchase.productID,
      'packageName': kPackageName,
    });
    if (result.data['success'] != true) {
      throw Exception('Server verification failed');
    }
  }

  // ── Premium status ────────────────────────────────────────────────────────

  Future<bool> isPremium() async {
    if (_uid.isEmpty) return false;
    try {
      final doc = await _firestore.collection('users').doc(_uid).get();
      return doc.data()?['isPremium'] == true;
    } catch (_) {
      return false;
    }
  }

  Stream<bool> streamIsPremium() {
    if (_uid.isEmpty) return Stream.value(false);
    return _firestore
        .collection('users')
        .doc(_uid)
        .snapshots()
        .map((doc) => doc.data()?['isPremium'] == true);
  }

  // ── Redeem promo code ─────────────────────────────────────────────────────

  /// Returns null on success, or an error message string on failure.
  Future<String?> redeemPromoCode(String code) async {
    if (_uid.isEmpty) return 'Not logged in';
    try {
      final callable =
          FirebaseFunctions.instance.httpsCallable('redeemPromoCode');
      await callable.call({'code': code.trim().toUpperCase()});
      return null;
    } on FirebaseFunctionsException catch (e) {
      return e.message ?? 'Invalid code';
    } catch (e) {
      return e.toString();
    }
  }

  // ── Deactivate (admin / refund use) ──────────────────────────────────────

  Future<void> deactivatePremium() async {
    if (_uid.isEmpty) return;
    await _firestore.collection('users').doc(_uid).update({
      'isPremium': false,
      'premiumExpiry': null,
    });
  }
}
