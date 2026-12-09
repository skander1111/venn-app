import 'dart:async';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One candidate the hot/cold service can lock onto.
class ProximityCandidate {
  final String uid;
  final String name;
  final double distanceMeters;
  final bool isBleVerified;

  const ProximityCandidate({
    required this.uid,
    required this.name,
    required this.distanceMeters,
    required this.isBleVerified,
  });
}

/// Snapshot of what the service is doing right now — drives the on-screen banner.
class HotColdState {
  final String partnerUid;
  final String partnerName;
  final double distanceMeters;
  final bool isBleVerified;
  final HotColdLevel level;
  final ProximityTrend trend;

  const HotColdState({
    required this.partnerUid,
    required this.partnerName,
    required this.distanceMeters,
    required this.isBleVerified,
    required this.level,
    required this.trend,
  });
}

enum ProximityTrend { unknown, approaching, holding, departing }

extension ProximityTrendStyle on ProximityTrend {
  String get arrow {
    switch (this) {
      case ProximityTrend.approaching: return '↗️';
      case ProximityTrend.departing:   return '↘️';
      case ProximityTrend.holding:     return '→';
      case ProximityTrend.unknown:     return '';
    }
  }

  String get label {
    switch (this) {
      case ProximityTrend.approaching: return 'getting closer';
      case ProximityTrend.departing:   return 'walking away';
      case ProximityTrend.holding:     return 'about the same';
      case ProximityTrend.unknown:     return '';
    }
  }
}

enum HotColdLevel { cool, warm, hot, burning }

extension HotColdLevelLabel on HotColdLevel {
  String get label {
    switch (this) {
      case HotColdLevel.cool:    return 'Cool';
      case HotColdLevel.warm:    return 'Warm';
      case HotColdLevel.hot:     return 'Hot';
      case HotColdLevel.burning: return 'Burning hot';
    }
  }

  String get emoji {
    switch (this) {
      case HotColdLevel.cool:    return '🟦';
      case HotColdLevel.warm:    return '🟨';
      case HotColdLevel.hot:     return '🟧';
      case HotColdLevel.burning: return '🔥';
    }
  }
}

/// Vibrates with rising cadence as a mutually-matched partner gets closer.
///
/// Defaults ON for every mutual match. Each match can be muted for the
/// session via [mute] / [unmute].
///
/// Intensity is encoded as cadence (Flutter's built-in HapticFeedback has
/// only three impact levels — varying the *interval* gives a much clearer
/// "getting closer" sensation than varying the impact alone).
class ProximityHotColdService {
  ProximityHotColdService() {
    _loadMutes();
  }

  static const _mutesKey = 'venn_radar_muted_uids';
  static const _soundKey = 'venn_radar_sound_on';

  final _muted = <String>{};
  final _stateController = StreamController<HotColdState?>.broadcast();
  final _mutesController = StreamController<Set<String>>.broadcast();
  // Fires once each time a mutual partner first becomes active in this session.
  final _appearedController = StreamController<String>.broadcast();

  // Last few distance samples per partner — used to compute approach trend.
  final _samples = <String, List<double>>{};
  // UIDs we've already celebrated this session (so the burst only fires once).
  final _seenThisSession = <String>{};

  Timer? _pulseTimer;
  HotColdState? _current;
  bool _paused = false;
  bool _soundOn = false;

  // Cached snapshot of the last update() so we can rebuild after resume.
  List<ProximityCandidate> _lastCandidates = const [];
  Set<String> _lastMutuals = const {};

  Stream<HotColdState?> get stateStream => _stateController.stream;
  Stream<Set<String>> get mutesStream => _mutesController.stream;
  /// Fires the partner's UID the first time they become the active partner
  /// in this session — used to trigger the heart-burst celebration.
  Stream<String> get appearedStream => _appearedController.stream;
  HotColdState? get current => _current;
  Set<String> get mutedUids => Set.unmodifiable(_muted);
  bool get soundOn => _soundOn;

  bool isMuted(String uid) => _muted.contains(uid);

  Future<void> _loadMutes() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_mutesKey) ?? const [];
    _muted.addAll(stored);
    _soundOn = prefs.getBool(_soundKey) ?? false;
    _mutesController.add(Set.unmodifiable(_muted));
  }

  Future<void> _persistMutes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_mutesKey, _muted.toList());
  }

  Future<void> setSoundOn(bool on) async {
    _soundOn = on;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_soundKey, on);
  }

  void mute(String uid) {
    _muted.add(uid);
    _persistMutes();
    _mutesController.add(Set.unmodifiable(_muted));
    if (_current?.partnerUid == uid) {
      _stop();
      // Re-evaluate without this partner — another mutual might be in range.
      update(candidates: _lastCandidates, mutualUids: _lastMutuals);
    }
  }

  void unmute(String uid) {
    _muted.remove(uid);
    _persistMutes();
    _mutesController.add(Set.unmodifiable(_muted));
    // Re-evaluate so an unmuted partner immediately re-locks if in range.
    update(candidates: _lastCandidates, mutualUids: _lastMutuals);
  }

  /// Stop pulsing without losing state. Call when app goes to background.
  void pause() {
    if (_paused) return;
    _paused = true;
    _pulseTimer?.cancel();
    _pulseTimer = null;
  }

  /// Resume pulsing if there's an active partner. Call when app returns.
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (_current != null) _restartPulse();
  }

  /// Call this every time the radar updates.
  ///
  /// [candidates] are everyone visible on the radar; [mutualUids] is the set of
  /// users this device has mutually matched with. The closest unmuted mutual
  /// candidate becomes the active partner.
  void update({
    required List<ProximityCandidate> candidates,
    required Set<String> mutualUids,
  }) {
    _lastCandidates = candidates;
    _lastMutuals = mutualUids;

    ProximityCandidate? closest;
    for (final c in candidates) {
      if (!mutualUids.contains(c.uid)) continue;
      if (_muted.contains(c.uid)) continue;
      if (closest == null || c.distanceMeters < closest.distanceMeters) {
        closest = c;
      }
    }

    if (closest == null) {
      _stop();
      return;
    }

    // Track recent samples for trend detection.
    final samples = _samples.putIfAbsent(closest.uid, () => <double>[]);
    samples.add(closest.distanceMeters);
    if (samples.length > 5) samples.removeAt(0);

    final trend = _trendFor(samples);

    final level = _levelFor(closest.distanceMeters, closest.isBleVerified);
    final next = HotColdState(
      partnerUid: closest.uid,
      partnerName: closest.name,
      distanceMeters: closest.distanceMeters,
      isBleVerified: closest.isBleVerified,
      level: level,
      trend: trend,
    );

    final partnerChanged = _current?.partnerUid != next.partnerUid;
    final levelChanged = _current?.level != next.level;

    _current = next;
    _stateController.add(next);

    // First-time celebration for this partner this session
    if (_seenThisSession.add(closest.uid)) {
      _appearedController.add(closest.uid);
    }

    if (!_paused &&
        (partnerChanged || levelChanged || _pulseTimer == null)) {
      _restartPulse();
    }
  }

  void _restartPulse() {
    _pulseTimer?.cancel();
    if (_paused) return;
    final state = _current;
    if (state == null) return;

    final interval = _intervalFor(state.level);

    // Fire one immediately so the user feels feedback right away,
    // then keep pulsing on the cadence until the level changes.
    _pulse(state.level);
    _pulseTimer = Timer.periodic(interval, (_) => _pulse(state.level));
  }

  void _pulse(HotColdLevel level) {
    if (_paused) return;
    switch (level) {
      case HotColdLevel.cool:
        HapticFeedback.lightImpact();
        break;
      case HotColdLevel.warm:
        HapticFeedback.mediumImpact();
        break;
      case HotColdLevel.hot:
        HapticFeedback.heavyImpact();
        break;
      case HotColdLevel.burning:
        // Two quick beats so it feels distinctly different from "hot"
        HapticFeedback.heavyImpact();
        Timer(const Duration(milliseconds: 120), HapticFeedback.heavyImpact);
        break;
    }
    if (_soundOn) {
      // Geiger-counter click — system sound, no asset needed.
      SystemSound.play(SystemSoundType.click);
    }
  }

  /// Compare oldest vs newest sample. We need at least 2 points and >2m
  /// of change to call a direction — otherwise it's "holding" / unknown.
  ProximityTrend _trendFor(List<double> samples) {
    if (samples.length < 2) return ProximityTrend.unknown;
    final delta = samples.last - samples.first;
    if (delta.abs() < 2) return ProximityTrend.holding;
    return delta < 0
        ? ProximityTrend.approaching
        : ProximityTrend.departing;
  }

  HotColdLevel _levelFor(double meters, bool isBle) {
    if (isBle || meters <= 10) return HotColdLevel.burning;
    if (meters <= 30) return HotColdLevel.hot;
    if (meters <= 60) return HotColdLevel.warm;
    return HotColdLevel.cool;
  }

  Duration _intervalFor(HotColdLevel level) {
    switch (level) {
      case HotColdLevel.cool:    return const Duration(seconds: 4);
      case HotColdLevel.warm:    return const Duration(milliseconds: 1800);
      case HotColdLevel.hot:     return const Duration(milliseconds: 900);
      case HotColdLevel.burning: return const Duration(milliseconds: 450);
    }
  }

  void _stop() {
    if (_current == null && _pulseTimer == null) return;
    _pulseTimer?.cancel();
    _pulseTimer = null;
    _current = null;
    _stateController.add(null);
  }

  void dispose() {
    _pulseTimer?.cancel();
    _stateController.close();
    _mutesController.close();
    _appearedController.close();
  }
}
