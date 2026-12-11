// Walks through every main screen of Venn on an Android test phone and takes
// a screenshot of each one. Runs on GitHub against the LOCAL Firebase
// emulators (seeded by tool/screenshots/seed.js), never the real project.
//
// flutter drive --driver=test_driver/integration_test.dart \
//   --target=integration_test/screens_test.dart \
//   --dart-define=VENN_SCREENSHOTS=true

import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dating_app/features/plans/presentation/plan_widgets.dart';
import 'package:dating_app/firebase_options.dart';
import 'package:dating_app/main.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _emulatorHost = '10.0.2.2'; // the CI machine, seen from the Android emulator
const _email = 'skander@venn.test';
const _password = 'venn-screenshots-123';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var shot = 0;
  final failures = <String>[];

  Future<void> settle(WidgetTester tester, [int ms = 1500]) async {
    // pumpAndSettle never settles with looping animations (map pulses,
    // spinners), so pump frames for a fixed time instead.
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> snap(WidgetTester tester, String name) async {
    shot++;
    await settle(tester, 600);
    await binding.takeScreenshot('${shot.toString().padLeft(2, '0')}-$name');
  }

  /// Runs one step; a failure is recorded (and screenshotted) instead of
  /// stopping the whole walk-through.
  Future<void> step(WidgetTester tester, String name, Future<void> Function() body) async {
    try {
      await body();
      final appError = tester.takeException();
      if (appError != null) failures.add('$name (app error): $appError');
    } catch (e) {
      failures.add('$name: $e');
      // ignore: avoid_print
      print('STEP FAILED [$name]: $e');
      try {
        await snap(tester, 'FAILED-$name');
      } catch (_) {}
    }
  }

  Future<void> tapText(WidgetTester tester, String text, {bool last = false}) async {
    final f = find.text(text);
    expect(f, findsWidgets, reason: 'no "$text" on screen');
    final target = last ? f.last : f.first;
    try {
      await tester.ensureVisible(target);
      await tester.pump(const Duration(milliseconds: 300));
    } catch (_) {
      // Not inside a scrollable: nothing to scroll.
    }
    if (target.evaluate().isNotEmpty) {
      await tester.tap(target, warnIfMissed: false);
    }
    await settle(tester);
  }

  Future<void> goBack(WidgetTester tester) async {
    await navigatorKey.currentState?.maybePop();
    await settle(tester);
  }

  Future<void> closeTopSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(20, 60));
    await settle(tester);
  }

  testWidgets('screenshots of every main screen', (tester) async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
    await FirebaseAuth.instance.signOut();
    await binding.convertFlutterSurfaceToImage();

    await tester.pumpWidget(const VennApp());
    await settle(tester, 3500); // splash

    await step(tester, 'onboarding', () async {
      await snap(tester, 'onboarding-first');
      for (var i = 0; i < 4; i++) {
        await tapText(tester, 'Next');
      }
      await snap(tester, 'onboarding-last');
      await tapText(tester, "Let's go outside");
      await settle(tester, 2000);
    });

    await step(tester, 'login', () async {
      await snap(tester, 'login');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), _email);
      await tester.enterText(fields.at(1), _password);
      await snap(tester, 'login-filled');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tapText(tester, 'Sign in', last: true);
      await settle(tester, 5000);
    });

    await step(tester, 'survey', () async {
      // The interests survey pops up shortly after the home screen loads.
      for (var i = 0; i < 16 && find.text('Skip').evaluate().isEmpty; i++) {
        await settle(tester, 500);
      }
      if (find.text('Skip').evaluate().isNotEmpty) {
        await snap(tester, 'interest-survey');
        await tapText(tester, 'Skip');
      }
    });

    await step(tester, 'plans', () async {
      await settle(tester, 2000);
      await snap(tester, 'plans-home');
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -700));
      await settle(tester);
      await snap(tester, 'plans-home-scrolled');
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 1400));
      await settle(tester);
    });

    await step(tester, 'plan-sheet', () async {
      await tester.tap(find.byType(PlanCard).first, warnIfMissed: false);
      await settle(tester, 2000);
      await snap(tester, 'plan-details');
      await closeTopSheet(tester);
    });

    await step(tester, 'create-plan', () async {
      await tapText(tester, 'Start a plan', last: true);
      await settle(tester, 1500);
      await snap(tester, 'create-plan');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Evening walk along the canal');
      await tester.enterText(fields.at(1), 'Hafen, Speicherstraße');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      await snap(tester, 'create-plan-filled');
      await tester.tap(find.byIcon(Icons.close_rounded).first, warnIfMissed: false);
      await settle(tester);
    });

    await step(tester, 'plan-chat', () async {
      await tapText(tester, "You're in");
      await settle(tester, 2500);
      await snap(tester, 'plan-chat');
      await tapText(tester, '💡', last: true);
      await settle(tester, 1200);
      await snap(tester, 'icebreakers');
      await closeTopSheet(tester);
      await goBack(tester);
    });

    // Make sure we're back on the tab bar before switching tabs.
    while (await navigatorKey.currentState?.maybePop() ?? false) {
      await settle(tester, 500);
    }

    await step(tester, 'map', () async {
      await tapText(tester, 'Map', last: true);
      await settle(tester, 9000); // map tiles
      await snap(tester, 'map');
    });

    await step(tester, 'chats', () async {
      await tapText(tester, 'Chats', last: true);
      await settle(tester, 2500);
      await snap(tester, 'chats');
      if (find.text('Lena').evaluate().isNotEmpty) {
        await tapText(tester, 'Lena', last: true);
        await settle(tester, 2500);
        await snap(tester, 'direct-message');
        await goBack(tester);
      }
    });

    while (await navigatorKey.currentState?.maybePop() ?? false) {
      await settle(tester, 500);
    }

    await step(tester, 'profile', () async {
      await tapText(tester, 'Profile', last: true);
      await settle(tester, 2500);
      await snap(tester, 'profile');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await settle(tester);
      await snap(tester, 'profile-scrolled');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -1200));
      await settle(tester);
      await snap(tester, 'profile-settings');
    });

    // Also save a plain-text log of failed steps next to the screenshots.
    final report = failures.isEmpty ? 'All steps passed.' : failures.join('\n');
    // ignore: avoid_print
    print('SCREENSHOT RUN REPORT:\n$report');
    // Add to (never replace) reportData: it also carries the screenshots.
    if (Platform.isAndroid) {
      binding.reportData ??= <String, dynamic>{};
      binding.reportData!['failures'] = failures;
    }
  });
}
