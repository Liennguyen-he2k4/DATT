import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import '../../../providers/auth_provider.dart';
import '../../../cubits/cafe/cafe_cubit.dart';
import '../../../providers/review_provider.dart';
import '../../../data/models/review_model.dart';

class ReviewHistoryScreen extends StatefulWidget {
  const ReviewHistoryScreen({super.key});

  @override
  State<ReviewHistoryScreen> createState() => _ReviewHistoryScreenState();
}

class _ReviewHistoryScreenState extends State<ReviewHistoryScreen> {
  static const Color _primary = Color(0xFF154212);
  static const Color _surface = Color(0xFFF9FAF2);
  static const Color _surfaceVariant = Color(0xFFE2E3DC);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userId = context.read<AuthProvider>().user?.uid;
      if (userId != null && userId.isNotEmpty) {
        context.read<ReviewProvider>().fetchReviewsForUser(userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final reviewProvider = context.watch<ReviewProvider>();

    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _surface,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
        centerTitle: false,
        title: const Text(
          'Lịch sử đánh giá',
          style: TextStyle(
            color: Color(0xFF191C18),
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: reviewProvider.isFetchingUserReviews
          ? const Center(
              child: CircularProgressIndicator(color: _primary),
            )
          : reviewProvider.userReviews.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.rate_review_outlined,
                          size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      const Text(
                        'Chưa có lịch sử đánh giá nào.',
                        style: TextStyle(
                          fontSize: 17,
                          color: Color(0xFF42493E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Hãy khám phá và đánh giá các quán cafe!',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: reviewProvider.userReviews.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final review = reviewProvider.userReviews[index];
                    return _HistoryReviewCard(review: review);
                  },
                ),
    );
  }
}

class _HistoryReviewCard extends StatelessWidget {
  final ReviewModel review;

  const _HistoryReviewCard({required this.review});

  static const Color _primary = Color(0xFF154212);
  static const Color _surfaceVariant = Color(0xFFE2E3DC);

  @override
  Widget build(BuildContext context) {
    // Lấy tên quán từ CafeCubit nếu có, fallback về cafeId
    final cafeCubit = context.watch<CafeCubit>();
    final cafe = cafeCubit.getCafeById(review.cafeId);
    final cafeName = cafe?.name ?? 'Quán #${review.cafeId}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: tên quán + ngày + sao
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: _surfaceVariant,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.local_cafe, color: _primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cafeName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: _primary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _formatDate(review.createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              // Sao đánh giá
              Row(
                children: List.generate(5, (i) {
                  return Icon(
                    i < review.rating.round()
                        ? Icons.star
                        : Icons.star_border,
                    size: 16,
                    color: _primary,
                  );
                }),
              ),
            ],
          ),

          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
          ],

          // Ảnh đính kèm (nếu có)
          if (review.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 80,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: review.imageUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final imageData = review.imageUrls[i];
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _buildImage(imageData),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildImage(String imageData) {
    if (imageData.startsWith('http')) {
      return Image.network(
        imageData,
        width: 80,
        height: 80,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: 80,
          height: 80,
          color: _surfaceVariant,
          child: const Icon(Icons.broken_image),
        ),
      );
    }
    try {
      final bytes = base64Decode(imageData);
      return Image.memory(
        bytes,
        width: 80,
        height: 80,
        fit: BoxFit.cover,
      );
    } catch (_) {
      return Container(
        width: 80,
        height: 80,
        color: _surfaceVariant,
        child: const Icon(Icons.broken_image),
      );
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/'
        '${dt.year}';
  }
}
