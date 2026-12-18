import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../config/screenshot_mode.dart';
import 'location_service.dart';

/// Keeps the user's position fresh while Venn is open, and only then.
///
/// Venn used to run a foreground service that reported the location every
/// 30 seconds, all day. That fights the whole idea of the app (use it, then
/// put the phone down), drains battery and needs background location. Now
/// the position is refreshed when the app opens or comes back to the front,
/// at most every few minutes, and never in the background. It never asks for
/// permission itself: the map does that when the user opens it.
class BackgroundLocationService with WidgetsBindingObserver {
  BackgroundLocationService._();
  static final _instance = BackgroundLocationService._();
  static bool _started = false;
  static DateTime? _lastUpdate;
  static const _minGap = Duration(minutes: 5);

  static Future<void> init() async {
    if (kScreenshotMode) return;
    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addObserver(_instance);
    }
    await _refresh();
  }

  static Future<void> stop() async {
    if (_started) {
      WidgetsBinding.instance.removeObserver(_instance);
      _started = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  static Future<void> _refresh() async {
    final last = _lastUpdate;
    if (last != null && DateTime.now().difference(last) < _minGap) return;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return;
      }
      _lastUpdate = DateTime.now();
      await LocationService().updateMyLocation();
    } catch (e) {
      debugPrint('[Location] refresh failed (ignored): $e');
    }
  }
}
