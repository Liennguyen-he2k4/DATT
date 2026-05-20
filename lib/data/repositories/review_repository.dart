import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/review_model.dart';

class ReviewRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Uuid _uuid = const Uuid();

  /// Upload ảnh review — lưu base64 trực tiếp vào document review
  /// Trả về list base64 strings (dùng làm imageUrls tạm)
  List<String> encodeImages(List<(String name, List<int> bytes)> images) {
    final List<String> base64List = [];
    for (final (name, bytes) in images) {
      base64List.add(base64Encode(bytes));
    }
    return base64List;
  }

  /// Lưu review vào Firestore collection "reviews"
  Future<void> addReview(ReviewModel review) async {
    await _firestore.collection('reviews').doc(review.id).set({
      'id': review.id,
      'cafeId': review.cafeId,
      'userId': review.userId,
      'userEmail': review.userEmail,
      'rating': review.rating,
      'comment': review.comment,
      'imageUrls': review.imageUrls,
      'createdAt': review.createdAt.toIso8601String(),
    });
  }

  /// Lấy danh sách review theo cafeId từ Firestore
  Future<List<ReviewModel>> getReviewsByCafe(String cafeId) async {
    final list = <ReviewModel>[];

    debugPrint('[ReviewRepo] getReviewsByCafe → querying cafeId="$cafeId"');

    // Query 1: cafeId là String (chuẩn hiện tại)
    final snapshotString = await _firestore
        .collection('reviews')
        .where('cafeId', isEqualTo: cafeId)
        .get();

    debugPrint('[ReviewRepo] Query String match: ${snapshotString.docs.length} docs');
    for (final doc in snapshotString.docs) {
      debugPrint('[ReviewRepo]   doc ${doc.id}: cafeId=${doc.data()['cafeId']} (${doc.data()['cafeId'].runtimeType})');
    }

    list.addAll(snapshotString.docs
        .map((doc) => ReviewModel.fromMap(doc.data(), doc.id)));

    // Query 2: cafeId là int (trường hợp bị lưu nhầm kiểu dữ liệu trước đó)
    final intCafeId = int.tryParse(cafeId);
    if (intCafeId != null) {
      final snapshotInt = await _firestore
          .collection('reviews')
          .where('cafeId', isEqualTo: intCafeId)
          .get();

      debugPrint('[ReviewRepo] Query int match: ${snapshotInt.docs.length} docs');

      list.addAll(snapshotInt.docs
          .map((doc) => ReviewModel.fromMap(doc.data(), doc.id)));
    }

    // Nếu vẫn không tìm thấy, thử lấy TẤT CẢ reviews để debug
    if (list.isEmpty) {
      final allDocs = await _firestore.collection('reviews').limit(10).get();
      debugPrint('[ReviewRepo] DEBUG: Total docs in collection: ${allDocs.docs.length}');
      for (final doc in allDocs.docs) {
        final data = doc.data();
        debugPrint('[ReviewRepo]   ALL doc ${doc.id}: cafeId=${data['cafeId']} (${data['cafeId'].runtimeType}), userId=${data['userId']}');
      }
    }

    // Lọc trùng lặp (nếu có)
    final uniqueList = {for (var review in list) review.id: review}.values.toList();

    // Sắp xếp phía client để không cần Firestore composite index
    uniqueList.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    debugPrint('[ReviewRepo] getReviewsByCafe → returning ${uniqueList.length} reviews');
    return uniqueList;
  }

  /// Lấy danh sách review theo userId từ Firestore
  Future<List<ReviewModel>> getReviewsByUser(String userId) async {
    final snapshot = await _firestore
        .collection('reviews')
        .where('userId', isEqualTo: userId)
        .get();

    final list = snapshot.docs
        .map((doc) => ReviewModel.fromMap(doc.data(), doc.id))
        .toList();

    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }
}