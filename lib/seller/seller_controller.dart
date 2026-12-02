import 'package:flutter/foundation.dart';

import '../commerce/commerce_api.dart';
import '../marketplace_api.dart';
import 'seller_api.dart';
import 'seller_models.dart';

class SellerProfileController extends ChangeNotifier {
  SellerProfileController({
    required this.api,
    required this.commerceApi,
    required this.kind,
    required this.sellerId,
  }) : _session = commerceApi.sessionRevision {
    if (!const {'business', 'private'}.contains(kind) || sellerId < 1) {
      throw ArgumentError('Invalid seller identity');
    }
    commerceApi.addListener(_sessionChanged);
  }

  final SellerApi api;
  final CommerceApi commerceApi;
  final String kind;
  final int sellerId;
  SellerProfile? profile;
  final listings = SellerListState<Listing>();
  final reviews = SellerListState<SellerReview>();
  bool loadingProfile = false, profileStale = false;
  Object? profileError;
  ReviewEligibility? eligibility;
  Object? eligibilityError, reviewError;
  bool loadingEligibility = false, submittingReview = false;
  bool _disposed = false;
  int _session,
      _profileRequest = 0,
      _listingRequest = 0,
      _reviewRequest = 0,
      _eligibilityRequest = 0;

  bool get isAuthenticated => commerceApi.isAuthenticated;
  bool get canWriteReview =>
      isAuthenticated &&
      eligibility?.canReview == true &&
      eligibility!.orders.isNotEmpty;
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void _sessionChanged() {
    if (_session == commerceApi.sessionRevision) return;
    _session = commerceApi.sessionRevision;
    _eligibilityRequest++;
    eligibility = null;
    eligibilityError = reviewError = null;
    loadingEligibility = submittingReview = false;
    _emit();
    if (isAuthenticated) loadEligibility();
  }

  Future<void> load({bool refresh = false}) => Future.wait([
    loadProfile(refresh: refresh),
    loadListings(refresh: refresh),
    loadReviews(refresh: refresh),
    loadEligibility(),
  ]);

  Future<void> loadProfile({bool refresh = false}) async {
    if (_disposed) return;
    final request = ++_profileRequest;
    loadingProfile = true;
    profileError = null;
    _emit();
    try {
      final result = await api.profile(kind, sellerId, refresh: refresh);
      if (_disposed || request != _profileRequest) return;
      profile = result.value;
      profileStale = result.stale || result.offline;
    } catch (error) {
      if (!_disposed && request == _profileRequest) {
        profileError = error;
        if (error is MarketplaceException &&
            const {403, 404, 410}.contains(error.statusCode)) {
          profile = null;
          profileStale = false;
          _listingRequest++;
          _reviewRequest++;
          listings.items = const [];
          reviews.items = const [];
          listings.loading = listings.loadingMore = listings.hasMore = false;
          reviews.loading = reviews.loadingMore = reviews.hasMore = false;
          eligibility = null;
          _eligibilityRequest++;
          loadingEligibility = false;
        }
      }
    } finally {
      if (!_disposed && request == _profileRequest) {
        loadingProfile = false;
        _emit();
      }
    }
  }

  Future<void> loadListings({bool more = false, bool refresh = false}) async {
    if (_disposed ||
        (more &&
            (listings.loading || listings.loadingMore || !listings.hasMore))) {
      return;
    }
    final request = ++_listingRequest;
    if (more) {
      listings.loadingMore = true;
    } else {
      listings.loading = true;
    }
    listings.error = null;
    _emit();
    try {
      final result = await api.listings(
        kind,
        sellerId,
        page: more ? listings.page + 1 : 1,
        refresh: refresh,
      );
      if (_disposed || request != _listingRequest) return;
      listings.items = more
          ? appendUniqueSellerItems(listings.items, result.value.items)
          : List.unmodifiable(result.value.items);
      listings.page = result.value.page;
      listings.hasMore = result.value.hasMore;
      listings.stale =
          result.stale || result.offline || (more && listings.stale);
    } catch (error) {
      if (!_disposed && request == _listingRequest) {
        listings.error = error;
        if (error is MarketplaceException &&
            const {403, 404, 410}.contains(error.statusCode)) {
          listings.items = const [];
          listings.hasMore = listings.stale = false;
          listings.page = 0;
        }
      }
    } finally {
      if (!_disposed && request == _listingRequest) {
        listings.loading = listings.loadingMore = false;
        _emit();
      }
    }
  }

  Future<void> loadReviews({bool more = false, bool refresh = false}) async {
    if (_disposed ||
        (more &&
            (reviews.loading || reviews.loadingMore || !reviews.hasMore))) {
      return;
    }
    final request = ++_reviewRequest;
    if (more) {
      reviews.loadingMore = true;
    } else {
      reviews.loading = true;
    }
    reviews.error = null;
    _emit();
    try {
      final result = await api.reviews(
        kind,
        sellerId,
        page: more ? reviews.page + 1 : 1,
        refresh: refresh,
      );
      if (_disposed || request != _reviewRequest) return;
      reviews.items = more
          ? appendUniqueSellerItems(reviews.items, result.value.items)
          : List.unmodifiable(result.value.items);
      reviews.page = result.value.page;
      reviews.hasMore = result.value.hasMore;
      reviews.stale = result.stale || result.offline || (more && reviews.stale);
    } catch (error) {
      if (!_disposed && request == _reviewRequest) {
        reviews.error = error;
        if (error is MarketplaceException &&
            const {403, 404, 410}.contains(error.statusCode)) {
          reviews.items = const [];
          reviews.hasMore = reviews.stale = false;
          reviews.page = 0;
        }
      }
    } finally {
      if (!_disposed && request == _reviewRequest) {
        reviews.loading = reviews.loadingMore = false;
        _emit();
      }
    }
  }

  Future<void> loadEligibility() async {
    if (_disposed || !isAuthenticated || loadingEligibility) return;
    final request = ++_eligibilityRequest;
    final session = commerceApi.sessionRevision;
    loadingEligibility = true;
    eligibilityError = null;
    _emit();
    try {
      final result = await commerceApi.get(
        'me/sellers/$kind/$sellerId/review-eligibility',
      );
      if (_disposed ||
          request != _eligibilityRequest ||
          session != commerceApi.sessionRevision) {
        return;
      }
      eligibility = ReviewEligibility.fromJson(
        Map<String, dynamic>.from(result['data'] as Map),
      );
    } catch (error) {
      if (!_disposed &&
          request == _eligibilityRequest &&
          session == commerceApi.sessionRevision) {
        eligibilityError = error;
      }
    } finally {
      if (!_disposed &&
          request == _eligibilityRequest &&
          session == commerceApi.sessionRevision) {
        loadingEligibility = false;
        _emit();
      }
    }
  }

  Future<bool> submitReview({
    required int orderId,
    required int rating,
    required String comment,
  }) async {
    final value = comment.trim();
    if (_disposed ||
        submittingReview ||
        !canWriteReview ||
        rating < 1 ||
        rating > 5 ||
        value.isEmpty ||
        value.runes.length > 2000 ||
        !eligibility!.orders.any((order) => order.id == orderId)) {
      return false;
    }
    final session = commerceApi.sessionRevision;
    submittingReview = true;
    reviewError = null;
    _emit();
    try {
      await commerceApi.post(
        'me/sellers/$kind/$sellerId/reviews',
        body: {'order_id': orderId, 'rating': rating, 'comment': value},
      );
      if (_disposed || session != commerceApi.sessionRevision) return false;
      // Only server acknowledgement makes a review visible; never insert a local review.
      await Future.wait([
        loadProfile(refresh: true),
        loadReviews(refresh: true),
        loadEligibility(),
      ]);
      return !_disposed && session == commerceApi.sessionRevision;
    } catch (error) {
      if (!_disposed && session == commerceApi.sessionRevision) {
        reviewError = error;
        if (error is CommerceException &&
            const {403, 409, 422}.contains(error.statusCode)) {
          await loadEligibility();
          if (error.statusCode == 409) {
            await Future.wait([
              loadProfile(refresh: true),
              loadReviews(refresh: true),
            ]);
          }
        }
      }
      return false;
    } finally {
      if (!_disposed && session == commerceApi.sessionRevision) {
        submittingReview = false;
        _emit();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    commerceApi.removeListener(_sessionChanged);
    super.dispose();
  }
}
