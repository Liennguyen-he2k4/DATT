import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/models/review_model.dart';
import '../data/repositories/review_repository.dart';

class ReviewProvider extends ChangeNotifier {
  final ReviewRepository _repository = ReviewRepository();
  final Uuid _uuid = const Uuid();

  bool isSubmitting = false;
  String? error;

  List<ReviewModel> _reviews = [];
  List<ReviewModel> get reviews => _reviews;
  bool isFetching = false;

  /// Lưu cafeId đang xem để biết khi submit xong cần thêm review vào đâu
  String _currentCafeId = '';

  List<ReviewModel> _userReviews = [];
  List<ReviewModel> get userReviews => _userReviews;
  bool isFetchingUserReviews = false;

  Future<void> fetchReviewsForCafe(String cafeId) async {
    _currentCafeId = cafeId;
    isFetching = true;
    error = null;
    notifyListeners();
    try {
      final remoteReviews = await _repository.getReviewsByCafe(cafeId);
      debugPrint('[ReviewProvider] fetchReviewsForCafe("$cafeId") → ${remoteReviews.length} remote reviews');

      // Merge: giữ lại review đã thêm cục bộ (từ submitReview) mà Firestore chưa trả về
      final remoteIds = remoteReviews.map((r) => r.id).toSet();
      final localOnlyReviews = _reviews.where(
        (r) => r.cafeId == cafeId && !remoteIds.contains(r.id),
      ).toList();

      _reviews = [...localOnlyReviews, ...remoteReviews];
      _reviews.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      debugPrint('[ReviewProvider] After merge: ${_reviews.length} total (${localOnlyReviews.length} local-only)');
    } catch (e) {
      // Nếu fetch lỗi, GIỮ NGUYÊN danh sách hiện tại (không xóa)
      error = e.toString();
      debugPrint('[ReviewProvider] fetchReviewsForCafe("$cafeId") ERROR: $e');
    }
    isFetching = false;
    notifyListeners();
  }

  Future<void> fetchReviewsForUser(String userId) async {
    isFetchingUserReviews = true;
    error = null;
    notifyListeners();
    try {
      _userReviews = await _repository.getReviewsByUser(userId);
      debugPrint('[ReviewProvider] fetchReviewsForUser("$userId") → ${_userReviews.length} reviews found');
    } catch (e) {
      _userReviews = [];
      error = e.toString();
      debugPrint('[ReviewProvider] fetchReviewsForUser("$userId") ERROR: $e');
    }
    isFetchingUserReviews = false;
    notifyListeners();
  }

  Future<bool> submitReview({
    required String cafeId,
    required String userId,
    required String userEmail,
    required double rating,
    required String comment,
    /// Danh sách ảnh dưới dạng (tên file, bytes) — hỗ trợ cả Web & Mobile
    required List<(String name, List<int> bytes)> images,
  }) async {
    try {
      isSubmitting = true;
      error = null;
      notifyListeners();

      // Encode ảnh thành base64 để lưu trực tiếp vào Firestore
      List<String> imageUrls = [];
      if (images.isNotEmpty) {
        try {
          imageUrls = _repository.encodeImages(images);
        } catch (_) {
          // Nếu encode ảnh thất bại, vẫn tiếp tục gửi review không kèm ảnh
        }
      }

      final review = ReviewModel(
        id: _uuid.v4(),
        cafeId: cafeId,
        userId: userId,
        userEmail: userEmail,
        rating: rating,
        comment: comment,
        imageUrls: imageUrls,
        createdAt: DateTime.now(),
      );

      // Lưu review vào Firestore
      await _repository.addReview(review);

      debugPrint('[ReviewProvider] submitReview OK → cafeId="$cafeId"');

      // ── QUAN TRỌNG: thêm review vào danh sách ngay lập tức ──
      // LUÔN thêm vào _reviews (danh sách review hiển thị trên cafe detail)
      _reviews.insert(0, review);
      // Cập nhật _currentCafeId
      _currentCafeId = cafeId;
      // Thêm vào danh sách review của user
      _userReviews.insert(0, review);

      isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      isSubmitting = false;
      error = e.toString();
      debugPrint('[ReviewProvider] submitReview ERROR: $e');
      notifyListeners();
      return false;
    }
  }
}