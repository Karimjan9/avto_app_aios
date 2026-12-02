import '../marketplace_api.dart';

class SellerBranch {
  const SellerBranch({
    required this.name,
    required this.address,
    required this.city,
  });
  factory SellerBranch.fromJson(Map<String, dynamic> json) => SellerBranch(
    name: json['name'] as String? ?? '',
    address: json['address'] as String? ?? '',
    city: json['city'] as String? ?? '',
  );
  final String name, address, city;
}

class SellerProfile {
  const SellerProfile({
    required this.id,
    required this.kind,
    required this.name,
    this.description = '',
    this.city = '',
    this.address,
    this.phone,
    this.branches = const [],
    this.listingCount = 0,
    this.reviewCount = 0,
    this.ratingAverage,
    this.canReceiveReviews = false,
  });
  factory SellerProfile.fromJson(Map<String, dynamic> json) => SellerProfile(
    id: (json['id'] as num).toInt(),
    kind: json['kind'] as String,
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    city: json['city'] as String? ?? '',
    address: json['address'] as String?,
    phone: json['phone'] as String?,
    branches: (json['branches'] as List? ?? [])
        .map(
          (value) =>
              SellerBranch.fromJson(Map<String, dynamic>.from(value as Map)),
        )
        .toList(),
    listingCount: (json['listing_count'] as num?)?.toInt() ?? 0,
    reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
    ratingAverage: num.tryParse(json['rating_average']?.toString() ?? '')
        ?.toDouble(),
    canReceiveReviews: json['can_receive_reviews'] == true,
  );
  final int id, listingCount, reviewCount;
  final String kind, name, description, city;
  final String? address, phone;
  final List<SellerBranch> branches;
  final double? ratingAverage;
  final bool canReceiveReviews;
  bool get isShop => kind == 'business';
}

class SellerReview {
  const SellerReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.authorName,
    required this.verifiedPurchase,
    this.createdAt,
  });
  factory SellerReview.fromJson(Map<String, dynamic> json) => SellerReview(
    id: (json['id'] as num).toInt(),
    rating: (json['rating'] as num).toInt(),
    comment: json['comment'] as String? ?? '',
    authorName: json['author_name'] as String? ?? '',
    verifiedPurchase: json['verified_purchase'] == true,
    createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
  );
  final int id, rating;
  final String comment, authorName;
  final bool verifiedPurchase;
  final DateTime? createdAt;
}

class ReviewOrder {
  const ReviewOrder({required this.id, required this.titles, this.createdAt});
  factory ReviewOrder.fromJson(Map<String, dynamic> json) => ReviewOrder(
    id: (json['id'] as num).toInt(),
    titles: (json['titles'] as List? ?? []).whereType<String>().toList(),
    createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
  );
  final int id;
  final List<String> titles;
  final DateTime? createdAt;
}

class ReviewEligibility {
  const ReviewEligibility({
    required this.canReview,
    required this.orders,
    this.reason,
  });
  factory ReviewEligibility.fromJson(Map<String, dynamic> json) =>
      ReviewEligibility(
        canReview: json['can_review'] == true,
        reason: json['reason'] as String?,
        orders: (json['orders'] as List? ?? [])
            .map(
              (value) =>
                  ReviewOrder.fromJson(Map<String, dynamic>.from(value as Map)),
            )
            .toList(),
      );
  final bool canReview;
  final String? reason;
  final List<ReviewOrder> orders;
}

class SellerPageData<T> {
  const SellerPageData({
    required this.items,
    required this.page,
    required this.lastPage,
  });
  final List<T> items;
  final int page, lastPage;
  bool get hasMore => page < lastPage;
}

class SellerResponse<T> {
  const SellerResponse(this.value, {this.stale = false, this.offline = false});
  final T value;
  final bool stale, offline;
}

class SellerListState<T> {
  List<T> items = const [];
  bool loading = false, loadingMore = false, stale = false, hasMore = false;
  int page = 0;
  Object? error;
}

SellerPageData<T> sellerPage<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic>) parse,
) {
  final meta = json['meta'] as Map? ?? const {};
  return SellerPageData(
    items: (json['data'] as List)
        .map((value) => parse(Map<String, dynamic>.from(value as Map)))
        .toList(),
    page: (meta['current_page'] as num?)?.toInt() ?? 1,
    lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
  );
}

List<T> appendUniqueSellerItems<T>(List<T> old, List<T> incoming) {
  int id(T item) => item is Listing ? item.id : (item as SellerReview).id;
  final result = {for (final item in old) id(item): item};
  for (final item in incoming) {
    result[id(item)] = item;
  }
  return List.unmodifiable(result.values);
}
