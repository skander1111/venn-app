import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

class NearbyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<DocumentSnapshot<Map<String, dynamic>>>> streamNearbyUsers({
    required GeoPoint centerPoint,
    double radiusInKm = 0.5,
  }) {
    final center = GeoFirePoint(centerPoint);

    GeoPoint geopointFrom(Map<String, dynamic> data) {
      final geo = data['geo'] as Map<String, dynamic>;
      return geo['geopoint'] as GeoPoint;
    }

    return GeoCollectionReference<Map<String, dynamic>>(
      _firestore.collection('users'),
    ).subscribeWithin(
      center: center,
      radiusInKm: radiusInKm,
      field: 'geo',
      geopointFrom: geopointFrom,
      queryBuilder: (query) => query.where('isVisible', isEqualTo: true),
    );
  }
}