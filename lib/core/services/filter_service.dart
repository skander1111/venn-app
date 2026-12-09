import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

const List<String> kAllInterests = [
  '🏋️ Gym',
  '☕ Coffee',
  '🎵 Music',
  '🎮 Gaming',
  '📚 Reading',
  '🎨 Art',
  '🏃 Running',
  '🍕 Food',
  '✈️ Travel',
  '📸 Photography',
  '🎭 Theatre',
  '🏄 Sports',
  '🧘 Wellness',
  '💻 Tech',
  '🎬 Films',
  '🐾 Pets',
  '🌿 Nature',
  '🎤 Music gigs',
];

class DiscoveryFilter {
  final int minAge;
  final int maxAge;
  final List<String> interests;

  const DiscoveryFilter({
    this.minAge = 18,
    this.maxAge = 50,
    this.interests = const [],
  });

  bool get isDefault =>
      minAge == 18 && maxAge == 50 && interests.isEmpty;

  DiscoveryFilter copyWith({
    int? minAge,
    int? maxAge,
    List<String>? interests,
  }) {
    return DiscoveryFilter(
      minAge: minAge ?? this.minAge,
      maxAge: maxAge ?? this.maxAge,
      interests: interests ?? this.interests,
    );
  }

  Map<String, dynamic> toMap() => {
    'minAge': minAge,
    'maxAge': maxAge,
    'interests': interests,
  };

  factory DiscoveryFilter.fromMap(Map<String, dynamic> map) {
    return DiscoveryFilter(
      minAge: (map['minAge'] as num?)?.toInt() ?? 18,
      maxAge: (map['maxAge'] as num?)?.toInt() ?? 50,
      interests: List<String>.from(map['interests'] ?? []),
    );
  }
}

class FilterService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String get _myUid => _auth.currentUser?.uid ?? '';

  Future<void> saveFilter(DiscoveryFilter filter) async {
    if (_myUid.isEmpty) return;
    await _firestore.collection('users').doc(_myUid).update({
      'discoveryFilter': filter.toMap(),
    });
  }

  Future<DiscoveryFilter> loadFilter() async {
    if (_myUid.isEmpty) return const DiscoveryFilter();
    final doc = await _firestore
        .collection('users')
        .doc(_myUid)
        .get();
    final filterMap = doc.data()?['discoveryFilter'];
    if (filterMap == null) return const DiscoveryFilter();
    return DiscoveryFilter.fromMap(Map<String, dynamic>.from(filterMap));
  }

  List<DocumentSnapshot<Map<String, dynamic>>> applyFilter(
    List<DocumentSnapshot<Map<String, dynamic>>> users,
    DiscoveryFilter filter,
  ) {
    if (filter.isDefault) return users;

    return users.where((doc) {
      final data = doc.data()!;

      final ageInt = (data['ageInt'] as num?)?.toInt() ?? 0;
      if (ageInt > 0) {
        if (ageInt < filter.minAge || ageInt > filter.maxAge) return false;
      }

      if (filter.interests.isNotEmpty) {
        final userInterests = List<String>.from(data['interests'] ?? []);
        if (!filter.interests.any((i) => userInterests.contains(i))) {
          return false;
        }
      }

      return true;
    }).toList();
  }
}
