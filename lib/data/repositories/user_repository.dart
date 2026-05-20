import 'package:cloud_firestore/cloud_firestore.dart';

class UserRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;


  Future<void> createUserIfNeeded(String uid, String email) async {
    final docRef = _firestore.collection('users').doc(uid);
    final doc = await docRef.get();
    if (!doc.exists) {
      await docRef.set({
        'email': email,
        'favorite_cafe': [],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> toggleFavorite(String uid, String cafeId, bool isAdding) async {
    final docRef = _firestore.collection('users').doc(uid);
    final doc = await docRef.get();
    if (!doc.exists) {
      await docRef.set({
        'favorite_cafe': isAdding ? [cafeId] : [],
      }, SetOptions(merge: true));
      return;
    }

    // Update array favorite_cafe
    await docRef.update({
      'favorite_cafe': isAdding 
          ? FieldValue.arrayUnion([cafeId])
          : FieldValue.arrayRemove([cafeId])
    });
  }
  /// Lưu ảnh đại diện dạng base64 vào Firestore
  Future<void> saveAvatar(String uid, String base64Image) async {
    await _firestore.collection('users').doc(uid).set({
      'avatarBase64': base64Image,
    }, SetOptions(merge: true));
  }

  /// Lấy ảnh đại diện dạng base64 từ Firestore
  Future<String?> getAvatar(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return doc.data()!['avatarBase64'] as String?;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<List<String>> getFavoriteIds(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        if (data.containsKey('favorite_cafe')) {
          return List<String>.from(data['favorite_cafe'] ?? []);
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }
}
