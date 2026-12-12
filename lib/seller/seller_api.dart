import '../marketplace_api.dart';
import 'seller_models.dart';
import 'seller_phone.dart';

/// Shares the app's public HTTP/cache client; never stores account data here.
class SellerApi {
  SellerApi({required this.api});
  final MarketplaceApi api;

  /// Older chat snapshots identify the seller's account but omit the shop.
  Future<Listing?> resolveChatListing(Listing snapshot) async {
    if ((snapshot.businessId ?? 0) > 0) return snapshot;
    return _currentChatListing(snapshot);
  }

  Future<Listing?> _currentChatListing(Listing snapshot) async {
    try {
      final result = await api.detail(snapshot.id);
      final listing = Listing.fromJson(
        result.data['data'] as Map<String, dynamic>,
        api.baseUri,
      );
      // A listing can change owners after the conversation starts.
      if (listing.id == snapshot.id &&
          (snapshot.businessId == null ||
              snapshot.businessId == listing.businessId) &&
          (snapshot.sellerId == null ||
              snapshot.sellerId == listing.sellerId) &&
          (listing.businessId ?? listing.sellerId ?? 0) > 0) {
        return listing;
      }
    } catch (_) {
      // The original seller can still have active listings after this one ends.
    }
    return (snapshot.sellerId ?? 0) > 0 ? snapshot : null;
  }

  Future<String?> chatPhone(Listing snapshot, int otherUserId) async {
    final listing = await _currentChatListing(snapshot);
    if (listing == null || listing.sellerId != otherUserId) return null;
    final number = sellerPhoneNumber(listing.contactPhone);
    if (number != null) return number;
    final shopId = listing.businessId;
    if (shopId == null || shopId <= 0) return null;
    try {
      final shop = await profile('business', shopId);
      return sellerPhoneNumber(shop.value.phone);
    } catch (_) {
      return null;
    }
  }

  Future<SellerResponse<SellerProfile>> profile(
    String kind,
    int id, {
    bool refresh = false,
  }) async {
    final result = await api.sellerProfile(kind, id, refresh: refresh);
    return SellerResponse(
      SellerProfile.fromJson(
        Map<String, dynamic>.from(result.data['data'] as Map),
      ),
      stale: result.stale,
      offline: result.offline,
    );
  }

  Future<SellerResponse<SellerPageData<Listing>>> listings(
    String kind,
    int id, {
    int page = 1,
    bool refresh = false,
  }) async {
    final result = await api.sellerListings(
      kind,
      id,
      page: page,
      refresh: refresh,
    );
    return SellerResponse(
      sellerPage(result.data, (json) => Listing.fromJson(json, api.baseUri)),
      stale: result.stale,
      offline: result.offline,
    );
  }

  Future<SellerResponse<SellerPageData<SellerReview>>> reviews(
    String kind,
    int id, {
    int page = 1,
    bool refresh = false,
  }) async {
    final result = await api.sellerReviews(
      kind,
      id,
      page: page,
      refresh: refresh,
    );
    return SellerResponse(
      sellerPage(result.data, SellerReview.fromJson),
      stale: result.stale,
      offline: result.offline,
    );
  }
}
