import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> saveProfile({
    required String name,
    required String age,
    required String bio,
  }) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    await _db.collection('users').doc(uid).set({
      'uid': uid,
      'name': name,
      'age': age,
      'bio': bio,
      'photoUrl': '',
      'interests': [],
      'isVisible': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<bool> profileExists() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc = await _db.collection('users').doc(uid).get();
    return doc.exists;
  }
}
