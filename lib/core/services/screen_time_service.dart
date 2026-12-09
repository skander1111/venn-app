import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Counts how long Venn has been open (in the foreground) today and fires
/// [onLimitReached] once per day when it passes [limit].
///
/// Venn is meant to get people *off* their phones, so after ~10 minutes we
/// gently say so instead of trying to keep them scrolling.
class ScreenTimeService with WidgetsBindingObserver {
  ScreenTimeService({
    required this.onLimitReached,
    this.limit = const Duration(minutes: 10),
  });

  final Duration limit;
  final VoidCallback onLimitReached;

  static const _kDate = 'screen_time_date';
  static const _kSeconds = 'screen_time_seconds';
  static const _kNudged = 'screen_time_nudged';

  Timer? _ticker;
  int _seconds = 0;
  bool _nudged = false;
  String _today = '';

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    final prefs = await SharedPreferences.getInstance();
    _today = _dateKey(DateTime.now());
    if (prefs.getString(_kDate) == _today) {
      _seconds = prefs.getInt(_kSeconds) ?? 0;
      _nudged = prefs.getBool(_kNudged) ?? false;
    } else {
      _seconds = 0;
      _nudged = false;
      await prefs.setString(_kDate, _today);
      await prefs.setInt(_kSeconds, 0);
      await prefs.setBool(_kNudged, false);
    }
    _resume();
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pause();
  }

  /// Minutes spent in Venn today (for display).
  int get minutesToday => _seconds ~/ 60;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else {
      _pause();
    }
  }

  void _resume() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) => _tick(15));
  }

  void _pause() {
    _ticker?.cancel();
    _ticker = null;
    _save();
  }

  Future<void> _tick(int s) async {
    final now = _dateKey(DateTime.now());
    if (now != _today) {
      _today = now;
      _seconds = 0;
      _nudged = false;
    }
    _seconds += s;
    if (!_nudged && _seconds >= limit.inSeconds) {
      _nudged = true;
      onLimitReached();
    }
    if (_seconds % 60 == 0) await _save();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDate, _today);
    await prefs.setInt(_kSeconds, _seconds);
    await prefs.setBool(_kNudged, _nudged);
  }

  static String _dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
}
