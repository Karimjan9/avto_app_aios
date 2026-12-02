import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'data/public_cache.dart';

class MarketplaceException implements Exception {
  const MarketplaceException(this.statusCode);
  final int statusCode;
}

class MarketplaceResponse {
  const MarketplaceResponse(
    this.data, {
    this.stale = false,
    this.offline = false,
  });
  final Map<String, dynamic> data;
  final bool stale, offline;
}

class Listing {
  Listing.fromJson(Map<String, dynamic> json, Uri baseUri)
    : id = json['id'] as int,
      title = json['title'] as String,
      price = _price(json['price']),
      currency = json['currency'] as String,
      section = json['section'] as String?,
      condition = json['condition'] as String?,
      status = json['status'] as String?,
      sellerId = (json['seller'] as Map?)?['id'] as int?,
      sellerName = (json['seller'] as Map?)?['name'] as String?,
      businessId = json['business_id'] as int?,
      businessBranchId = json['business_branch_id'] as int?,
      businessName = (json['business'] as Map?)?['name'] as String?,
      contactPhone = json['contact_phone'] as String?,
      stockQuantity = (json['details'] as Map?)?['stock_quantity'] as int?,
      deliveryAvailable =
          (json['details'] as Map?)?['delivery_available'] == true,
      pickupAvailable = (json['details'] as Map?)?['pickup_available'] == true,
      city = json['city'] as String? ?? '',
      description = json['description'] as String? ?? '',
      imageUrl = _imageUrl(json, baseUri);

  final int id;
  final String title, price, currency, city, description;
  final String? imageUrl;
  final String? section;
  final String? condition;
  final String? status, sellerName, businessName, contactPhone;
  final int? sellerId, businessId, businessBranchId, stockQuantity;
  final bool deliveryAvailable, pickupAvailable;

  bool get canOrder =>
      section == 'parts' &&
      status == 'published' &&
      businessId != null &&
      (stockQuantity ?? 0) > 0 &&
      (deliveryAvailable || pickupAvailable);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'price': price,
    'currency': currency,
    if (section != null) 'section': section,
    if (condition != null) 'condition': condition,
    if (status != null) 'status': status,
    if (sellerId != null) 'seller': {'id': sellerId, 'name': sellerName},
    if (businessId != null) 'business_id': businessId,
    if (businessBranchId != null) 'business_branch_id': businessBranchId,
    if (businessName != null) 'business': {'name': businessName},
    if (contactPhone != null) 'contact_phone': contactPhone,
    'details': {
      if (stockQuantity != null) 'stock_quantity': stockQuantity,
      'delivery_available': deliveryAvailable,
      'pickup_available': pickupAvailable,
    },
    'city': city,
    'description': description,
    'images': [
      if (imageUrl != null) {'url': imageUrl},
    ],
  };

  static String _price(Object? value) {
    final parsed = num.tryParse(value.toString());
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      throw const FormatException('Invalid listing price');
    }
    return value.toString();
  }

  static String? _imageUrl(Map<String, dynamic> json, Uri baseUri) {
    final images = json['images'] as List? ?? [];
    if (images.isEmpty) return null;
    final image = images.first as Map;
    final value =
        image['thumbnail_url'] ?? image['display_url'] ?? image['url'];
    if (value is! String || value.isEmpty) return null;
    final uri = baseUri.resolve(value);
    return ['https', 'http'].contains(uri.scheme) ? uri.toString() : null;
  }

  String get formattedPrice {
    final parts = price.split('.');
    final whole = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
    final fraction = parts.length > 1 && parts[1] != '00' ? '.${parts[1]}' : '';
    return '$whole$fraction ${currency == 'UZS' ? 'so‘m' : currency}';
  }
}

/// One shared HTTP client, with origin-scoped public GET cache and deduplication.
class MarketplaceApi {
  MarketplaceApi({http.Client? client, PublicCache? cache, String? baseUrl})
    : _client = client ?? http.Client(),
      cache = cache ?? PublicCache(),
      baseUri = Uri.parse(
        '${(baseUrl ?? const String.fromEnvironment('API_BASE_URL', defaultValue: 'https://platform.buxoroavto.uz/api/v1')).replaceAll(RegExp(r'/+$'), '')}/',
      );

  final http.Client _client;
  final PublicCache cache;
  final Uri baseUri;
  final _inFlight = <String, Future<Map<String, dynamic>>>{};
  bool _closed = false;

  Future<MarketplaceResponse> vehicleCatalog(
    String kind, {
    int? parentId,
    int page = 1,
  }) {
    if (!['makes', 'models', 'generations', 'variants'].contains(kind) ||
        page < 1 ||
        (kind != 'makes' && (parentId == null || parentId <= 0))) {
      throw ArgumentError('Invalid vehicle catalog request');
    }
    final parentKey = switch (kind) {
      'models' => 'vehicle_make_id',
      'generations' => 'vehicle_model_id',
      'variants' => 'vehicle_generation_id',
      _ => null,
    };
    return _get(
      'catalog/vehicles/$kind',
      query: {
        'section': 'cars',
        'page': '$page',
        'per_page': '100',
        ?parentKey: '$parentId',
      },
      freshFor: const Duration(minutes: 5),
      maxAge: const Duration(days: 1),
      allowStale: false,
    );
  }

  /// Compatibility is always checked live; cached results cannot assert fitment.
  Future<MarketplaceResponse> vehicleParts(
    int variantId,
    int year, {
    int page = 1,
  }) {
    if (variantId <= 0 ||
        page < 1 ||
        year < 1900 ||
        year > DateTime.now().year + 1) {
      throw ArgumentError('Invalid vehicle fitment request');
    }
    return _get(
      'parts',
      query: {
        'vehicle_variant_id': '$variantId',
        'year': '$year',
        'page': '$page',
        'per_page': '20',
      },
      freshFor: Duration.zero,
      maxAge: Duration.zero,
      refresh: true,
      allowStale: false,
    );
  }

  Future<MarketplaceResponse> partOffers(int partId, {int page = 1}) {
    if (partId <= 0 || page < 1) {
      throw ArgumentError('Invalid part offer request');
    }
    return _get(
      'parts/$partId/offers',
      query: {'page': '$page', 'per_page': '12'},
      freshFor: Duration.zero,
      maxAge: Duration.zero,
      refresh: true,
      allowStale: false,
    );
  }

  Future<MarketplaceResponse> catalog({bool refresh = false}) => _get(
    'catalog',
    freshFor: const Duration(days: 1),
    maxAge: const Duration(days: 7),
    refresh: refresh,
  );

  Future<MarketplaceResponse> listings({
    Map<String, String> query = const {},
    bool refresh = false,
    void Function(MarketplaceResponse)? onCached,
  }) => _get(
    'listings',
    query: {'per_page': '12', ...query},
    freshFor: const Duration(minutes: 1),
    maxAge: const Duration(hours: 24),
    refresh: refresh,
    onCached: onCached,
  );

  Future<MarketplaceResponse> detail(
    int id, {
    bool refresh = false,
    void Function(MarketplaceResponse)? onCached,
  }) => _get(
    'listings/$id',
    freshFor: const Duration(seconds: 15),
    maxAge: const Duration(hours: 1),
    refresh: refresh,
    onCached: onCached,
  );

  /// Business and private sellers have distinct IDs and public profiles.
  Future<MarketplaceResponse> sellerProfile(
    String kind,
    int id, {
    bool refresh = false,
  }) => _get(
    _sellerPath(kind, id),
    freshFor: const Duration(seconds: 30),
    maxAge: const Duration(hours: 1),
    refresh: refresh,
  );

  Future<MarketplaceResponse> sellerListings(
    String kind,
    int id, {
    int page = 1,
    bool refresh = false,
  }) => _get(
    '${_sellerPath(kind, id)}/listings',
    query: {'page': '$page', 'per_page': '12'},
    freshFor: const Duration(seconds: 30),
    maxAge: const Duration(hours: 1),
    refresh: refresh,
  );

  Future<MarketplaceResponse> sellerReviews(
    String kind,
    int id, {
    int page = 1,
    bool refresh = false,
  }) => _get(
    '${_sellerPath(kind, id)}/reviews',
    query: {'page': '$page', 'per_page': '10'},
    freshFor: const Duration(seconds: 30),
    maxAge: const Duration(hours: 1),
    refresh: refresh,
  );

  String _sellerPath(String kind, int id) {
    if (!['business', 'private'].contains(kind) || id <= 0) {
      throw ArgumentError('Invalid seller identity');
    }
    return 'sellers/$kind/$id';
  }

  Future<MarketplaceResponse> _get(
    String path, {
    Map<String, String> query = const {},
    required Duration freshFor,
    required Duration maxAge,
    bool refresh = false,
    bool allowStale = true,
    void Function(MarketplaceResponse)? onCached,
  }) async {
    if (_closed) throw StateError('MarketplaceApi is closed');
    final keys = query.keys.toList()..sort();
    final uri = baseUri
        .resolve(path)
        .replace(
          queryParameters: query.isEmpty
              ? null
              : {for (final key in keys) key: query[key]!},
        );
    final key = uri.toString();
    var cached = await cache.read(key, maxAge);
    if (cached != null) {
      try {
        _validate(path, cached.data);
      } catch (_) {
        await cache.remove(key);
        cached = null;
      }
    }
    if (_closed) throw StateError('MarketplaceApi is closed');
    if (cached != null) {
      final fresh = cache.now().difference(cached.savedAt) < freshFor;
      if (fresh && !refresh) return MarketplaceResponse(cached.data);
      onCached?.call(MarketplaceResponse(cached.data, stale: true));
    }
    try {
      final pending = _inFlight.putIfAbsent(key, () async {
        try {
          final response = await _client
              .get(uri, headers: {'Accept': 'application/json'})
              .timeout(const Duration(seconds: 12));
          if (response.statusCode != 200) {
            throw MarketplaceException(response.statusCode);
          }
          final data = jsonDecode(
            utf8.decode(response.bodyBytes),
          ) as Map<String, dynamic>;
          _validate(path, data);
          if (_closed) throw StateError('MarketplaceApi is closed');
          await cache.put(key, data);
          if (_closed) await cache.flush();
          return data;
        } finally {
          _inFlight.remove(key);
        }
      });
      return MarketplaceResponse(await pending);
    } catch (error) {
      final rejected =
          error is MarketplaceException &&
          error.statusCode >= 400 &&
          error.statusCode < 500 &&
          error.statusCode != 408 &&
          error.statusCode != 429;
      if (rejected) await cache.remove(key);
      if (allowStale && !rejected && cached != null) {
        return MarketplaceResponse(cached.data, stale: true, offline: true);
      }
      rethrow;
    }
  }

  void _validate(String path, Map<String, dynamic> json) {
    if (path.startsWith('catalog/vehicles/')) {
      for (final item in json['data'] as List) {
        if (item is! Map ||
            item['id'] is! int ||
            (item['id'] as int) <= 0 ||
            item['name'] is! String ||
            (item['name'] as String).trim().isEmpty) {
          throw const FormatException('Invalid vehicle catalog');
        }
      }
      _validatePages(json);
    } else if (path == 'parts') {
      for (final item in json['data'] as List) {
        if (item is! Map ||
            item['id'] is! int ||
            (item['id'] as int) <= 0 ||
            item['title'] is! String ||
            (item['title'] as String).trim().isEmpty ||
            item['status'] != 'active') {
          throw const FormatException('Invalid compatible part');
        }
      }
      _validatePages(json['meta'] as Map);
    } else if (path == 'catalog') {
      final data = json['data'] as Map<String, dynamic>;
      for (final section in data['sections'] as List) {
        if (section['code'] is! String || section['name'] is! String) {
          throw const FormatException('Invalid catalog');
        }
      }
    } else if (path == 'listings' ||
        (path.startsWith('parts/') && path.endsWith('/offers')) ||
        (path.startsWith('sellers/') && path.endsWith('/listings'))) {
      for (final item in json['data'] as List) {
        Listing.fromJson(item as Map<String, dynamic>, baseUri);
        if (path.startsWith('parts/') &&
            (item['part_product_id'] != int.parse(path.split('/')[1]) ||
                item['section'] != 'parts')) {
          throw const FormatException('Part offer product mismatch');
        }
      }
      final meta = json['meta'] as Map<String, dynamic>;
      if (meta['current_page'] is! int || meta['last_page'] is! int) {
        throw const FormatException('Invalid pagination');
      }
      if (path.startsWith('parts/')) _validatePages(meta);
    } else if (path.startsWith('sellers/')) {
      if (path.endsWith('/reviews')) {
        final reviews = json['data'] as List;
        for (final review in reviews) {
          if (review is! Map ||
              review['id'] is! int ||
              review['rating'] is! int ||
              (review['rating'] as int) < 1 ||
              (review['rating'] as int) > 5 ||
              review['comment'] is! String ||
              review['author_name'] is! String ||
              review['verified_purchase'] != true) {
            throw const FormatException('Invalid seller review');
          }
        }
        final meta = json['meta'] as Map<String, dynamic>;
        if (meta['current_page'] is! int || meta['last_page'] is! int) {
          throw const FormatException('Invalid review pagination');
        }
      } else {
        final seller = json['data'] as Map<String, dynamic>;
        final segments = path.split('/');
        if (seller['id'] != int.parse(segments.last) ||
            seller['kind'] != segments[1] ||
            seller['name'] is! String ||
            seller['listing_count'] is! int ||
            seller['review_count'] is! int ||
            (seller['rating_average'] != null &&
                seller['rating_average'] is! num)) {
          throw const FormatException('Invalid seller profile');
        }
      }
    } else {
      Listing.fromJson(json['data'] as Map<String, dynamic>, baseUri);
    }
  }

  void _validatePages(Map json) {
    if (json['current_page'] is! int ||
        json['last_page'] is! int ||
        (json['current_page'] as int) < 1 ||
        (json['last_page'] as int) < (json['current_page'] as int)) {
      throw const FormatException('Invalid pagination');
    }
  }

  void close() {
    _closed = true;
    _client.close();
    unawaited(cache.flush());
  }
}
