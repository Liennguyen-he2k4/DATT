import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../data/models/cafe_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../cubits/map/map_cubit.dart';
import '../../../cubits/map/map_state.dart';
import '../../../providers/review_provider.dart';
import '../review/write_review_screen.dart';
import '../../../cubits/favorite/favorite_cubit.dart';
import '../../../data/services/directions_service.dart';

class CafeDetailScreen extends StatefulWidget {
  final CafeModel cafe;

  const CafeDetailScreen({
    super.key,
    required this.cafe,
  });

  static const Color primary = Color(0xFF154212);
  static const Color background = Color(0xFFF9FAF2);
  static const Color surfaceVariant = Color(0xFFE2E3DC);

  @override
  State<CafeDetailScreen> createState() => _CafeDetailScreenState();
}

class _CafeDetailScreenState extends State<CafeDetailScreen> {
  String _formatPrice(int price) {
    return '${price.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]},',
    )} ₫';
  }

  String _formatDistance(LatLng? currentPosition) {
    if (currentPosition == null) return 'Đang xác định';

    final distance = const Distance().as(
      LengthUnit.Meter,
      currentPosition,
      LatLng(widget.cafe.latitude, widget.cafe.longitude),
    );

    if (distance < 1000) {
      return '${distance.round()} m';
    }

    return '${(distance / 1000).toStringAsFixed(1)} km';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReviewProvider>().fetchReviewsForCafe(widget.cafe.id);
    });
  }

  Future<void> _openWriteReview() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bạn cần đăng nhập để đánh giá quán'),
        ),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WriteReviewScreen(cafe: widget.cafe),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mapState = context.watch<MapCubit>().state;
    final authProvider = context.watch<AuthProvider>();
    final reviewProvider = context.watch<ReviewProvider>();

    final currentPosition = mapState.currentPosition;
    final cafePosition = LatLng(widget.cafe.latitude, widget.cafe.longitude);

    final featuredItems = widget.cafe.featuredMenu.take(2).toList();
    final allDrinks = widget.cafe.prices.entries.toList();
    final favoriteCubit = context.watch<FavoriteCubit>();
    final isSaved = favoriteCubit.isFavorite(widget.cafe.id);

    return Scaffold(
      backgroundColor: CafeDetailScreen.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 330,
                backgroundColor: Colors.transparent,
                automaticallyImplyLeading: false,
                flexibleSpace: FlexibleSpaceBar(
                  background: FlutterMap(
                    options: MapOptions(
                      initialCenter: cafePosition,
                      initialZoom: 13.5,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.my_app',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: cafePosition,
                            width: 54,
                            height: 54,
                            child: Container(
                              decoration: BoxDecoration(
                                color: CafeDetailScreen.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                              ),
                              child: const Icon(
                                Icons.local_cafe,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -28),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: CafeDetailScreen.background,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(34),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 160),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 48,
                            height: 5,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),

                        const SizedBox(height: 28),

                        Text(
                          widget.cafe.name,
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          widget.cafe.description,
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade700,
                            height: 1.4,
                          ),
                        ),

                        const SizedBox(height: 18),

                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _InfoChip(
                              icon: Icons.location_on_outlined,
                              text: _formatDistance(currentPosition),
                            ),
                            _InfoChip(
                              icon: Icons.schedule,
                              text: widget.cafe.openingHours,
                            ),
                            if (widget.cafe.tags.isNotEmpty)
                              _InfoChip(
                                icon: Icons.local_offer_outlined,
                                text: widget.cafe.tags.first,
                              ),
                            _InfoChip(
                              icon: Icons.star,
                              text: '${widget.cafe.rating} (${widget.cafe.reviewCount})',
                            ),
                          ],
                        ),

                        const SizedBox(height: 36),

                        const Text(
                          'Featured Menu',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 18),

                        GridView.builder(
                          itemCount: featuredItems.length,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 18,
                            mainAxisSpacing: 18,
                            childAspectRatio: 0.72,
                          ),
                          itemBuilder: (context, index) {
                            final itemName = featuredItems[index];
                            final price = widget.cafe.prices[itemName] ?? 0;

                            return _MenuCard(
                              title: itemName,
                              price: _formatPrice(price),
                              imageUrl: widget.cafe.imageUrl,
                            );
                          },
                        ),

                        const SizedBox(height: 38),

                        const Text(
                          'All Drinks',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 14),

                        ...allDrinks.map(
                              (entry) => _DrinkRow(
                            title: entry.key,
                            price: _formatPrice(entry.value),
                          ),
                        ),

                        const SizedBox(height: 38),

                        ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: SizedBox(
                            height: 220,
                            child: FlutterMap(
                              options: MapOptions(
                                initialCenter: cafePosition,
                                initialZoom: 14,
                                interactionOptions:
                                const InteractionOptions(
                                  flags: InteractiveFlag.none,
                                ),
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.example.my_app',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: cafePosition,
                                      width: 44,
                                      height: 44,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: CafeDetailScreen.primary,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 3,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.location_on,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        // ── Section Đánh giá ───────────────────────────────
                        const SizedBox(height: 38),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Đánh giá',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _openWriteReview,
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: CafeDetailScreen.primary,
                              ),
                              label: const Text(
                                'Viết đánh giá',
                                style: TextStyle(
                                  color: CafeDetailScreen.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        if (reviewProvider.isFetching)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: CircularProgressIndicator(
                                color: CafeDetailScreen.primary,
                              ),
                            ),
                          )
                        else if (reviewProvider.error != null && reviewProvider.reviews.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFDAD6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  size: 48,
                                  color: Color(0xFF93000A),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Lỗi tải đánh giá',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.red.shade900,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Text(
                                    reviewProvider.error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (reviewProvider.reviews.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            decoration: BoxDecoration(
                              color: CafeDetailScreen.surfaceVariant,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.rate_review_outlined,
                                  size: 48,
                                  color: Colors.grey.shade500,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Chưa có đánh giá nào',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Hãy là người đầu tiên đánh giá quán này!',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: reviewProvider.reviews.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final review = reviewProvider.reviews[index];
                              return _ReviewCard(review: review);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 10,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _TopCircleButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.pop(context),
                  ),
                  _TopCircleButton(
                    icon: isSaved ? Icons.bookmark : Icons.bookmark_border,
                    onTap: () {
                      context.read<FavoriteCubit>().toggleFavorite(widget.cafe);

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isSaved ? 'Đã bỏ lưu quán' : 'Đã lưu quán'),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          Positioned(
            left: 18,
            right: 18,
            bottom: 18,
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 58,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CafeDetailScreen.surfaceVariant,
                        foregroundColor: CafeDetailScreen.primary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: _openWriteReview,
                      icon: const Icon(Icons.star_border),
                      label: const Text(
                        'Review',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // Đi bộ
                Expanded(
                  child: SizedBox(
                    height: 58,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CafeDetailScreen.surfaceVariant,
                        foregroundColor: CafeDetailScreen.primary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: () async {
                        await context
                            .read<MapCubit>()
                            .drawRouteToCafe(widget.cafe, mode: TransportMode.walking);

                        if (!context.mounted) return;
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.directions_walk, size: 20),
                      label: const Text(
                        'Đi bộ',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // Xe hơi
                Expanded(
                  child: SizedBox(
                    height: 58,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CafeDetailScreen.primary,
                        foregroundColor: Colors.white,
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      onPressed: () async {
                        await context
                            .read<MapCubit>()
                            .drawRouteToCafe(widget.cafe, mode: TransportMode.driving);

                        if (!context.mounted) return;
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.directions_car, size: 20),
                      label: const Text(
                        'Xe hơi',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Review Card ──────────────────────────────────────────────────────────────
class _ReviewCard extends StatelessWidget {
  final dynamic review;

  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: CafeDetailScreen.surfaceVariant,
                child: Text(
                  (review.userEmail as String).isNotEmpty
                      ? (review.userEmail as String)[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: CafeDetailScreen.primary,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.userEmail as String,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _formatDate(review.createdAt as DateTime),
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
                    i < (review.rating as double).round()
                        ? Icons.star
                        : Icons.star_border,
                    size: 16,
                    color: CafeDetailScreen.primary,
                  );
                }),
              ),
            ],
          ),
          if ((review.comment as String).isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              review.comment as String,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
          ],
          // Ảnh đính kèm (nếu có)
          if ((review.imageUrls as List).isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 80,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: (review.imageUrls as List).length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final imageData = (review.imageUrls as List)[i] as String;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _buildReviewImage(imageData),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReviewImage(String imageData) {
    if (imageData.startsWith('http')) {
      return Image.network(
        imageData,
        width: 80,
        height: 80,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: 80,
          height: 80,
          color: CafeDetailScreen.surfaceVariant,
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
        color: CafeDetailScreen.surfaceVariant,
        child: const Icon(Icons.broken_image),
      );
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoChip({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: CafeDetailScreen.surfaceVariant,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: CafeDetailScreen.primary),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: CafeDetailScreen.primary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final String title;
  final String price;
  final String imageUrl;

  const _MenuCard({
    required this.title,
    required this.price,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Image.network(
              imageUrl,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) {
                return Container(
                  color: CafeDetailScreen.surfaceVariant,
                  child: const Icon(Icons.local_cafe),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          price,
          style: TextStyle(
            fontSize: 15,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }
}

class _DrinkRow extends StatelessWidget {
  final String title;
  final String price;

  const _DrinkRow({
    required this.title,
    required this.price,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 17),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 18),
            ),
          ),
          Text(
            price,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _TopCircleButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.92),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(
            icon,
            color: Colors.black87,
            size: 26,
          ),
        ),
      ),
    );
  }
}