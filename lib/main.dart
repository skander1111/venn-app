import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/services/analytics_service.dart';
import 'core/services/language_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/background_location_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/chat/presentation/chat_page.dart';
import 'features/groups/presentation/group_chat_page.dart';
import 'features/groups/presentation/intent_inbox_page.dart';
import 'features/places/presentation/place_detail_page.dart';
import 'features/splash/presentation/splash_screen.dart';
import 'firebase_options.dart';

// Must be top-level
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
    RemoteMessage message) async {
  await Firebase.initializeApp();
}

final navigatorKey = GlobalKey<NavigatorState>();
final analytics = FirebaseAnalytics.instance;
final localeNotifier = ValueNotifier<Locale>(const Locale('en'));

void main() async {
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // ── Crashlytics setup ──────────────────────────────────────
    FlutterError.onError = (errorDetails) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };

    // Disable Crashlytics in debug mode to avoid noise
    await FirebaseCrashlytics.instance
        .setCrashlyticsCollectionEnabled(!kDebugMode);

    // ── FCM background handler ─────────────────────────────────
    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );

    // ── Background location ────────────────────────────────────
    try {
      await BackgroundLocationService.init();
    } catch (_) {}

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    runApp(const VennApp());
  }, (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack);
  });
}

// ── Entry point — splash → onboarding (first launch) or auth ─────────────────

class _AppEntry extends StatelessWidget {
  const _AppEntry();

  @override
  Widget build(BuildContext context) {
    return const SplashScreen();
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class VennApp extends StatefulWidget {
  const VennApp({super.key});

  @override
  State<VennApp> createState() => _VennAppState();
}

class _VennAppState extends State<VennApp> {
  @override
  void initState() {
    super.initState();
    LanguageService.loadLocale().then((locale) {
      localeNotifier.value = locale;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initNotifications();
    });
  }

  Future<void> _initNotifications() async {
    await NotificationService.init(context);
    _setupDeepLinks();
  }

  void _setupDeepLinks() {
    FirebaseMessaging.instance
        .getInitialMessage()
        .then((message) {
      if (message != null) _handleMessage(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
  }

  void _handleMessage(RemoteMessage message) {
    final type = message.data['type'];
    final chatId = message.data['chatId'];
    final senderId = message.data['senderId'];
    final senderName = message.data['senderName'] ?? 'Chat';

    if (type == 'message' && chatId != null && chatId.isNotEmpty) {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => ChatPage(
            chatId: chatId,
            otherUserId: senderId ?? '',
            otherUserName: senderName,
          ),
        ),
      );
    }

    if (type == 'rating') {
      navigatorKey.currentState?.pushNamed('/profile');
    }

    if (type == 'match') {
      navigatorKey.currentState?.pushNamed('/matches');
    }

    // ── Nearby stories / place story → open place detail ──
    if (type == 'nearby_stories' || type == 'place_story') {
      final placeId = message.data['placeId'] ?? '';
      final placeName = message.data['placeName'] ?? '';
      if (placeId.isNotEmpty) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => PlaceDetailPage(
              placeId: placeId,
              placeName: placeName,
              placeCategory: 'place',
            ),
          ),
        );
      }
    }

    // ── Intent match → open the matching group chat directly ──
    // Sent by `notifyMatchingSubscribers` Cloud Function with:
    //   data.type     = "intent_match"
    //   data.groupId  = the matching group's id
    //   data.categoryId, data.city  (informational)
    if (type == 'intent_match') {
      final groupId = (message.data['groupId'] ?? '').toString();
      final groupName = (message.data['groupName'] ?? 'Group').toString();
      if (groupId.isNotEmpty) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => GroupChatPage(
              groupId: groupId,
              groupName: groupName,
            ),
          ),
        );
      } else {
        // No specific group → fall back to the inbox so the user still sees
        // matches even if the payload is partial.
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => const IntentInboxPage(),
          ),
        );
      }
    }

    // Track notification opens
    if (type != null) {
      AnalyticsService.logEvent('notification_opened', {'type': type});
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: localeNotifier,
      builder: (context, locale, _) {
        return MaterialApp(
          title: 'Venn',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.theme,
          locale: locale,
          supportedLocales: LanguageService.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          navigatorObservers: [
            FirebaseAnalyticsObserver(analytics: analytics),
          ],
          home: const _AppEntry(),
        );
      },
    );
  }
}
