import '../cart/cart_controller.dart';
import '../l10n/app_strings.dart';
import 'chat_data.dart';

/// A cart product and a sample chat can share a product ID across sellers.
ChatThread previewProduct(CartProduct product) {
  for (final thread in sampleChatThreads) {
    if (thread.id == product.id && thread.sellerId == product.sellerId) {
      return thread;
    }
  }
  final seller = CartController.sellers.firstWhere(
    (seller) => seller.id == product.sellerId,
  );
  return ChatThread(
    id: 'cart-${product.id}-${seller.id}',
    title: product.title,
    category: ChatListingCategory.parts,
    preview: AppText.cartStartConversation,
    productImage: product.image,
    avatarImage: 'assets/images/chats/${seller.id}.jpg',
    sellerId: seller.id,
    sellerName: seller.name,
    price: product.price,
    time: '',
    side: ChatSide.purchase,
    messages: const [],
  );
}

List<ChatThread> otherPreviewListings(ChatThread current) {
  final listings = {
    for (final item in [
      ...sampleChatThreads,
      ...CartController.products.map(previewProduct),
    ])
      if (item.sellerId == current.sellerId && item.id != current.id)
        item.id: item,
  };
  return listings.values.toList();
}
