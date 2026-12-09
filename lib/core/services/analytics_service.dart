import 'package:firebase_analytics/firebase_analytics.dart';

class AnalyticsService {
  static final _analytics = FirebaseAnalytics.instance;

  // ── Generic event ──────────────────────────────────────────
  static Future<void> logEvent(
    String name, [
    Map<String, Object>? parameters,
  ]) async {
    await _analytics.logEvent(name: name, parameters: parameters);
  }

  // ── Auth events ────────────────────────────────────────────
  static Future<void> logRegister() async {
    await _analytics.logSignUp(signUpMethod: 'email');
  }

  static Future<void> logLogin() async {
    await _analytics.logLogin(loginMethod: 'email');
  }

  static Future<void> logLogout() async {
    await _analytics.logEvent(name: 'logout');
  }

  // ── Discovery events ───────────────────────────────────────
  static Future<void> logLikeUser(String userId) async {
    await _analytics.logEvent(
      name: 'like_user',
      parameters: {'target_uid': userId},
    );
  }

  static Future<void> logPassUser(String userId) async {
    await _analytics.logEvent(
      name: 'pass_user',
      parameters: {'target_uid': userId},
    );
  }

  static Future<void> logMatch(String matchId) async {
    await _analytics.logEvent(
      name: 'new_match',
      parameters: {'match_id': matchId},
    );
  }

  // ── Chat events ────────────────────────────────────────────
  static Future<void> logSendMessage(String chatId) async {
    await _analytics.logEvent(
      name: 'send_message',
      parameters: {'chat_id': chatId},
    );
  }

  static Future<void> logOpenChat(String chatId) async {
    await _analytics.logEvent(
      name: 'open_chat',
      parameters: {'chat_id': chatId},
    );
  }

  // ── Story events ───────────────────────────────────────────
  static Future<void> logPostStory(String type) async {
    await _analytics.logEvent(
      name: 'post_story',
      parameters: {'story_type': type},
    );
  }

  static Future<void> logViewStory(String groupId) async {
    await _analytics.logEvent(
      name: 'view_story',
      parameters: {'group_id': groupId},
    );
  }

  // ── Place events ───────────────────────────────────────────
  static Future<void> logAddPlace(String placeId) async {
    await _analytics.logEvent(
      name: 'add_place',
      parameters: {'place_id': placeId},
    );
  }

  static Future<void> logOpenPlace(String placeId) async {
    await _analytics.logEvent(
      name: 'open_place',
      parameters: {'place_id': placeId},
    );
  }

  static Future<void> logPostPlaceStory(String placeId) async {
    await _analytics.logEvent(
      name: 'post_place_story',
      parameters: {'place_id': placeId},
    );
  }

  // ── Reputation events ──────────────────────────────────────
  static Future<void> logRateUser({
    required String targetUid,
    required int stars,
  }) async {
    await _analytics.logEvent(
      name: 'rate_user',
      parameters: {
        'target_uid': targetUid,
        'stars': stars,
      },
    );
  }

  // ── Map events ─────────────────────────────────────────────
  static Future<void> logOpenMap() async {
    await _analytics.logEvent(name: 'open_map');
  }

  // ── BLE events ─────────────────────────────────────────────
  static Future<void> logBleScan(int devicesFound) async {
    await _analytics.logEvent(
      name: 'ble_scan',
      parameters: {'devices_found': devicesFound},
    );
  }

  // ── User properties ────────────────────────────────────────
  static Future<void> setUserId(String uid) async {
    await _analytics.setUserId(id: uid);
  }

  static Future<void> setUserProperties({
    required String discoveryMode,
  }) async {
    await _analytics.setUserProperty(
      name: 'discovery_mode',
      value: discoveryMode,
    );
  }
}
