import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/agora_config.dart';

class LiveService {
  RtcEngine? _engine;
  bool _isInChannel = false;

  // ── Firestore live session signaling ─────────────────────────────────────

  Future<void> startLiveSession({
    required String groupId,
    required String hostName,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance.collection('groups').doc(groupId).update({
      'isLive': true,
      'liveHostUid': uid,
      'liveHostName': hostName,
      'liveStartedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> endLiveSession(String groupId) async {
    await FirebaseFirestore.instance.collection('groups').doc(groupId).update({
      'isLive': false,
      'liveHostUid': FieldValue.delete(),
      'liveHostName': FieldValue.delete(),
      'liveStartedAt': FieldValue.delete(),
    });
  }

  Stream<Map<String, dynamic>?> streamLiveSession(String groupId) {
    return FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .snapshots()
        .map((snap) {
      final data = snap.data();
      if (data == null || data['isLive'] != true) return null;
      return {
        'hostUid': data['liveHostUid'] ?? '',
        'hostName': data['liveHostName'] ?? '',
        'startedAt': data['liveStartedAt'],
      };
    });
  }

  // ── Agora RTC ─────────────────────────────────────────────────────────────

  Future<bool> requestPermissions() async {
    final camera = await Permission.camera.request();
    final mic = await Permission.microphone.request();
    return camera.isGranted && mic.isGranted;
  }

  Future<void> init({
    void Function(int uid)? onUserJoined,
    void Function(int uid)? onUserOffline,
  }) async {
    _engine = createAgoraRtcEngine();
    await _engine!.initialize(RtcEngineContext(
      appId: AgoraConfig.appId,
      channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
    ));
    await _engine!.enableVideo();

    _engine!.registerEventHandler(RtcEngineEventHandler(
      onUserJoined: (_, uid, __) => onUserJoined?.call(uid),
      onUserOffline: (_, uid, __) => onUserOffline?.call(uid),
    ));
  }

  Future<void> joinChannel({
    required String channelId,
    required bool isHost,
  }) async {
    await _engine!.setClientRole(
      role: isHost
          ? ClientRoleType.clientRoleBroadcaster
          : ClientRoleType.clientRoleAudience,
    );
    await _engine!.startPreview();
    await _engine!.joinChannel(
      token: AgoraConfig.token.isEmpty ? '' : AgoraConfig.token,
      channelId: channelId,
      uid: 0,
      options: ChannelMediaOptions(
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
        publishCameraTrack: isHost,
        publishMicrophoneTrack: isHost,
        clientRoleType: isHost
            ? ClientRoleType.clientRoleBroadcaster
            : ClientRoleType.clientRoleAudience,
      ),
    );
    _isInChannel = true;
  }

  Future<void> leaveChannel() async {
    if (!_isInChannel) return;
    await _engine?.leaveChannel();
    _isInChannel = false;
  }

  Future<void> switchCamera() => _engine!.switchCamera();
  Future<void> setMicMuted(bool muted) =>
      _engine!.muteLocalAudioStream(muted);
  Future<void> setCameraOff(bool off) =>
      _engine!.muteLocalVideoStream(off);

  Widget localView() {
    return AgoraVideoView(
      controller: VideoViewController(
        rtcEngine: _engine!,
        canvas: const VideoCanvas(uid: 0),
      ),
    );
  }

  Widget remoteView(int uid, String channelId) {
    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: _engine!,
        canvas: VideoCanvas(uid: uid),
        connection: RtcConnection(channelId: channelId),
      ),
    );
  }

  Future<void> dispose() async {
    await leaveChannel();
    await _engine?.release();
    _engine = null;
  }
}
