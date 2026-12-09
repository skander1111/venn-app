import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class ProfileService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _storage = FirebaseStorage.instance;

  Future<void> saveProfile({
    required String name,
    required String age,
    required String bio,
    List<String> interests = const [],
    List<String> openTo = const [],
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Not logged in');

    final ageInt = int.tryParse(age) ?? 0;

    await _firestore.collection('users').doc(uid).set({
      'name': name,
      'age': age,
      'ageInt': ageInt,
      'bio': bio,
      'interests': interests,
      'openTo': openTo,
      'isVisible': true,
      'discoveryMode': 'both',
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateProfile({
    required String name,
    required String age,
    required String bio,
    List<String> interests = const [],
    List<String> openTo = const [],
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Not logged in');

    final ageInt = int.tryParse(age) ?? 0;

    await _firestore.collection('users').doc(uid).update({
      'name': name,
      'age': age,
      'ageInt': ageInt,
      'bio': bio,
      'interests': interests,
      'openTo': openTo,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateIntents(List<String> intents) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    await _firestore.collection('users').doc(uid).update({
      'openTo': intents,
    });
  }

  /// Uploads main profile photo (index 0 slot).
  Future<String> uploadProfilePhoto(File file) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Not logged in');

    final ref = _storage
        .ref()
        .child('profile_photos')
        .child(uid)
        .child('photo_0.jpg');

    final uploadTask = await ref.putFile(
      file,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    final url = await uploadTask.ref.getDownloadURL();

    // Update both legacy photoUrl and photoUrls array
    final doc = await _firestore.collection('users').doc(uid).get();
    final existing = List<String>.from(doc.data()?['photoUrls'] ?? []);
    if (existing.isEmpty) {
      existing.add(url);
    } else {
      existing[0] = url;
    }

    await _firestore.collection('users').doc(uid).update({
      'photoUrl': url,
      'photoUrls': existing,
    });

    return url;
  }

  /// Uploads a photo at [index] (0–5). Returns the download URL.
  Future<String> uploadAdditionalPhoto(File file, int index) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Not logged in');

    final ref = _storage
        .ref()
        .child('profile_photos')
        .child(uid)
        .child('photo_$index.jpg');

    final task = await ref.putFile(
      file,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    final url = await task.ref.getDownloadURL();

    final doc = await _firestore.collection('users').doc(uid).get();
    final existing = List<String>.from(doc.data()?['photoUrls'] ?? []);

    while (existing.length <= index) {
      existing.add('');
    }
    existing[index] = url;

    await _firestore.collection('users').doc(uid).update({
      'photoUrls': existing,
      'photoUrl': existing[0], // keep first as main
    });

    return url;
  }

  /// Deletes the photo at [index] from Storage and Firestore.
  Future<void> deletePhoto(int index) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    try {
      await _storage
          .ref()
          .child('profile_photos')
          .child(uid)
          .child('photo_$index.jpg')
          .delete();
    } catch (_) {}

    final doc = await _firestore.collection('users').doc(uid).get();
    final existing = List<String>.from(doc.data()?['photoUrls'] ?? []);

    if (index < existing.length) {
      existing.removeAt(index);
    }

    await _firestore.collection('users').doc(uid).update({
      'photoUrls': existing,
      'photoUrl': existing.isNotEmpty ? existing[0] : '',
    });
  }

  Future<void> updateVisibility(bool isVisible) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    await _firestore.collection('users').doc(uid).update({
      'isVisible': isVisible,
    });
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> streamMyProfile() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Not logged in');

    return _firestore.collection('users').doc(uid).snapshots();
  }
}
