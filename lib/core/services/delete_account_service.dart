import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class DeleteAccountService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _storage = FirebaseStorage.instance;

  Future<void> deleteAccount({required String password}) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not logged in');
    if (user.email == null) throw Exception('No email on account');

    // Step 1: Re-authenticate (required by Firebase before deletion)
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);

    final uid = user.uid;

    // Step 2: Delete profile photo from Storage
    try {
      await _storage
          .ref()
          .child('profile_photos')
          .child('$uid.jpg')
          .delete();
    } catch (_) {
      // Photo may not exist — ignore
    }

    // Step 3: Delete user Firestore document
    await _firestore.collection('users').doc(uid).delete();

    // Step 4: Delete likes given
    final likes = await _firestore
        .collection('likes')
        .doc(uid)
        .collection('given')
        .get();
    for (final doc in likes.docs) {
      await doc.reference.delete();
    }

    // Step 5: Delete ratings received
    final ratingsReceived = await _firestore
        .collection('ratings')
        .doc(uid)
        .collection('received')
        .get();
    for (final doc in ratingsReceived.docs) {
      await doc.reference.delete();
    }

    // Step 6: Delete blocks
    final blocks = await _firestore
        .collection('blocks')
        .doc(uid)
        .collection('blocked')
        .get();
    for (final doc in blocks.docs) {
      await doc.reference.delete();
    }

    // Step 7: Delete Firebase Auth account
    await user.delete();
  }
}
