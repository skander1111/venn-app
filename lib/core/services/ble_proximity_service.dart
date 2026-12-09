import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';

class VennDevice {
  final String uid;
  final String name;
  final String endpointId;
  final String proximityLabel;
  final bool isVeryClose;

  const VennDevice({
    required this.uid,
    required this.name,
    required this.endpointId,
    required this.proximityLabel,
    required this.isVeryClose,
  });
}

class BleProximityService {
  static const _vennPrefix = 'VENN:';
  static const _serviceId = 'com.venn.nearby';

  final _vennDevices = <String, VennDevice>{};
  final _controller = StreamController<List<VennDevice>>.broadcast();
  bool _isAdvertising = false;
  bool _isScanning = false;

  Stream<List<VennDevice>> get vennDevicesStream => _controller.stream;
  List<VennDevice> get currentDevices => _vennDevices.values.toList();
  bool get isAdvertising => _isAdvertising;
  bool get isScanning => _isScanning;

  // ── Permissions ────────────────────────────────────────────────────────────

  Future<bool> _requestPermissions() async {
    final statuses = await [
      Permission.bluetoothAdvertise,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
      Permission.nearbyWifiDevices,
    ].request();
    return statuses.values.every(
      (s) => s == PermissionStatus.granted || s == PermissionStatus.limited,
    );
  }

  // ── Advertising ────────────────────────────────────────────────────────────

  /// Broadcasts VENN:{uid} so other Venn users can detect this phone.
  Future<bool> startAdvertising() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;

    final granted = await _requestPermissions();
    if (!granted) return false;

    try {
      await Nearby().startAdvertising(
        _vennPrefix + uid,
        Strategy.P2P_CLUSTER,
        onConnectionInitiated: (endpointId, info) async {
          // Accept connections so peers can detect us
          await Nearby().acceptConnection(
            endpointId,
            onPayLoadRecieved: (endpointId, payload) {},
            onPayloadTransferUpdate: (endpointId, update) {},
          );
        },
        onConnectionResult: (endpointId, status) {},
        onDisconnected: (endpointId) {},
        serviceId: _serviceId,
      );
      _isAdvertising = true;
      return true;
    } catch (e) {
      _isAdvertising = false;
      return false;
    }
  }

  Future<void> stopAdvertising() async {
    try {
      await Nearby().stopAdvertising();
    } catch (_) {}
    _isAdvertising = false;
  }

  // ── Discovery ──────────────────────────────────────────────────────────────

  /// Discovers nearby devices advertising VENN:{uid}.
  /// Looks up each found UID in Firestore to get user profile.
  Future<void> startScan({
    required Function(List<VennDevice>) onUpdate,
  }) async {
    _isScanning = true;

    await _requestPermissions();

    try {
      await Nearby().startDiscovery(
        _vennPrefix + (FirebaseAuth.instance.currentUser?.uid ?? ''),
        Strategy.P2P_CLUSTER,
        onEndpointFound: (endpointId, endpointName, serviceId) async {
          if (!endpointName.startsWith(_vennPrefix)) return;

          final uid = endpointName.replaceFirst(_vennPrefix, '');
          if (uid.isEmpty) return;

          final myUid = FirebaseAuth.instance.currentUser?.uid;
          if (uid == myUid) return;

          // Already in list — skip
          if (_vennDevices.containsKey(uid)) return;

          try {
            final userDoc = await FirebaseFirestore.instance
                .collection('users')
                .doc(uid)
                .get();

            if (!userDoc.exists) return;

            final data = userDoc.data()!;
            final userName = (data['name'] ?? 'Unknown').toString();
            final isVisible = data['isVisible'] as bool? ?? true;

            if (!isVisible) return;

            _vennDevices[uid] = VennDevice(
              uid: uid,
              name: userName,
              endpointId: endpointId,
              proximityLabel: '📡 Nearby',
              isVeryClose: true,
            );

            _controller.add(_vennDevices.values.toList());
            onUpdate(_vennDevices.values.toList());
          } catch (_) {}
        },
        onEndpointLost: (endpointId) {
          if (endpointId == null) return;
          _vennDevices.removeWhere(
              (uid, device) => device.endpointId == endpointId);
          _controller.add(_vennDevices.values.toList());
          onUpdate(_vennDevices.values.toList());
        },
        serviceId: _serviceId,
      );
    } catch (e) {
      _isScanning = false;
    }
  }

  Future<void> stopScan() async {
    _isScanning = false;
    try {
      await Nearby().stopDiscovery();
    } catch (_) {}
    _vennDevices.clear();
    _controller.add([]);
  }

  /// Stops all nearby_connections activity (advertising + discovery + endpoints).
  Future<void> stopAll() async {
    _isScanning = false;
    _isAdvertising = false;
    try {
      await Nearby().stopAllEndpoints();
      await Nearby().stopDiscovery();
      await Nearby().stopAdvertising();
    } catch (_) {}
    _vennDevices.clear();
    _controller.add([]);
  }

  void dispose() {
    stopAll();
    _controller.close();
  }
}
