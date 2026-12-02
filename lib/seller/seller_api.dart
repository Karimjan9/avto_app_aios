import '../marketplace_api.dart';
import 'seller_models.dart';

/// Shares the app's public HTTP/cache client; never stores account data here.
class SellerApi {
  SellerApi({required this.api});
  final MarketplaceApi api;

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
