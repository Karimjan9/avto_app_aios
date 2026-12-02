import '../marketplace_api.dart';

class LiveCartLine {
  const LiveCartLine(this.listing, {this.quantity = 1, this.selected = true});
  final Listing listing;
  final int quantity;
  final bool selected;
  int get id => listing.id;
  String get groupKey =>
      '${listing.businessId}:${listing.businessBranchId}:${listing.currency}';
  LiveCartLine copyWith({Listing? listing, int? quantity, bool? selected}) =>
      LiveCartLine(
        listing ?? this.listing,
        quantity: quantity ?? this.quantity,
        selected: selected ?? this.selected,
      );
}

class LiveCartGroup {
  LiveCartGroup(this.key, Iterable<LiveCartLine> items)
    : lines = List.unmodifiable(items);
  final String key;
  final List<LiveCartLine> lines;
  List<LiveCartLine> get selected =>
      lines.where((line) => line.selected).toList();
  String? get sellerName =>
      lines.first.listing.businessName ?? lines.first.listing.sellerName;
  String get currency => lines.first.listing.currency;
  int get selectedTotal => selected.fold(
    0,
    (total, line) => total + moneyMinor(line.listing.price) * line.quantity,
  );
}

enum OrderCheckIssue {
  unavailable,
  stock,
  fulfillment,
  groupChanged,
  ownListing,
}

class OrderReview {
  OrderReview({
    required this.groupKey,
    required Iterable<LiveCartLine> lines,
    this.issues = const {},
    this.changed = false,
    required this.cartRevision,
  }) : lines = List.unmodifiable(lines);
  final String groupKey;
  final List<LiveCartLine> lines;
  final Map<int, OrderCheckIssue> issues;
  final bool changed;
  final int cartRevision;
  bool get canSubmit =>
      lines.isNotEmpty &&
      lines.length <= 20 &&
      issues.isEmpty &&
      (deliveryAvailable || pickupAvailable);
  bool get deliveryAvailable =>
      lines.isNotEmpty && lines.every((line) => line.listing.deliveryAvailable);
  bool get pickupAvailable =>
      lines.isNotEmpty && lines.every((line) => line.listing.pickupAvailable);
  String get currency => lines.isEmpty ? '' : lines.first.listing.currency;
  int get total => lines.fold(
    0,
    (sum, line) => sum + moneyMinor(line.listing.price) * line.quantity,
  );
  String get fingerprint => lines
      .map(
        (line) =>
            '${line.id}/${line.quantity}/${line.listing.price}/${line.groupKey}/${line.listing.stockQuantity}/${line.listing.deliveryAvailable}/${line.listing.pickupAvailable}/${line.listing.status}',
      )
      .join('|');
}

class OrderDelivery {
  const OrderDelivery({
    required this.fulfillment,
    required this.recipientName,
    required this.contactPhone,
    this.address = '',
  });
  final String fulfillment, recipientName, contactPhone, address;
  bool get valid =>
      ['delivery', 'pickup'].contains(fulfillment) &&
      recipientName.trim().isNotEmpty &&
      recipientName.trim().length <= 100 &&
      RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(contactPhone.trim()) &&
      (fulfillment != 'delivery' || address.trim().isNotEmpty) &&
      address.trim().length <= 1000;
  Map<String, dynamic> toJson() => {
    'fulfillment': fulfillment,
    'recipient_name': recipientName.trim(),
    'contact_phone': contactPhone.trim(),
    'delivery_address': fulfillment == 'delivery' ? address.trim() : null,
  };
}

class LiveOrderItem {
  LiveOrderItem.fromJson(Map<String, dynamic> json)
    : listingId = json['listing_id'] as int?,
      quantity = (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice = json['unit_price']?.toString() ?? '0',
      title = (json['snapshot'] as Map?)?['title']?.toString() ?? '';
  final int? listingId;
  final int quantity;
  final String unitPrice, title;
}

class LiveOrder {
  LiveOrder.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      status = json['status'] as String,
      total = json['total'].toString(),
      currency = json['currency'] as String,
      fulfillment = json['fulfillment'] as String,
      recipientName = json['recipient_name']?.toString() ?? '',
      contactPhone = json['contact_phone']?.toString() ?? '',
      deliveryAddress = json['delivery_address']?.toString() ?? '',
      clientRequestId = json['client_request_id'] as String?,
      createdAt = DateTime.tryParse(json['created_at']?.toString() ?? ''),
      items = List.unmodifiable(
        (json['items'] as List? ?? []).map(
          (item) =>
              LiveOrderItem.fromJson(Map<String, dynamic>.from(item as Map)),
        ),
      );
  final int id;
  final String status,
      total,
      currency,
      fulfillment,
      recipientName,
      contactPhone,
      deliveryAddress;
  final String? clientRequestId;
  final DateTime? createdAt;
  final List<LiveOrderItem> items;
  bool get canCancel => status == 'pending';
}

/// Money arithmetic stays in minor units, including currencies shown with no
/// fractional digits in most listings.
int moneyMinor(String price) {
  final pieces = price.split('.');
  final whole = int.tryParse(pieces.first) ?? 0;
  final fraction = pieces.length > 1
      ? ('${pieces[1]}00').substring(0, 2)
      : '00';
  return whole * 100 + (int.tryParse(fraction) ?? 0);
}

String orderMoney(int minor, String currency) {
  final whole = (minor ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  final fraction = minor % 100;
  return '$whole${fraction == 0 ? '' : '.${fraction.toString().padLeft(2, '0')}'} $currency';
}

class OrderReviewChanged implements Exception {
  const OrderReviewChanged(this.review);
  final OrderReview review;
}

class OrderFlowException implements Exception {
  const OrderFlowException(this.code);
  final String code;
}
