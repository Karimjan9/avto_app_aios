import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import 'chat_attachment.dart';

enum ChatSide { purchase, sale }

enum ChatListingCategory { vehicles, parts }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.time,
    this.textKey,
    this.text,
    this.outgoing = false,
    this.readByPeer = false,
    this.attachment,
    this.unread = false,
  }) : assert((textKey == null) != (text == null)),
       assert(!outgoing || !unread);

  final String id;
  final AppText? textKey;
  final String? text;
  final bool outgoing;
  final bool readByPeer;
  final ChatAttachment? attachment;
  final bool unread;
  final String time;

  String textFor(AppLanguage language) =>
      textKey?.inLanguage(language) ?? text!;

  ChatMessage asRead() => unread
      ? ChatMessage(
          id: id,
          time: time,
          textKey: textKey,
          text: text,
          attachment: attachment,
        )
      : this;
}

class ChatThread {
  const ChatThread({
    required this.id,
    required this.title,
    required this.category,
    required this.preview,
    required this.productImage,
    this.avatarImage,
    required this.sellerId,
    required this.sellerName,
    this.sellerPhone,
    required this.price,
    required this.time,
    required this.side,
    required this.messages,
    this.initiallyPinned = false,
  });

  final String id;
  final AppText title;
  final ChatListingCategory category;
  final AppText preview;
  final String productImage;
  final String? avatarImage;
  final String sellerId, sellerName;
  final String? sellerPhone;
  final int price;

  /// A null time represents a conversation last active yesterday.
  final String? time;
  final ChatSide side;
  final List<ChatMessage> messages;
  final bool initiallyPinned;

  String timeLabel(AppLanguage language) =>
      time ?? AppText.yesterday.inLanguage(language);

  String priceLabel(AppLanguage language) {
    final amount = price.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
    final currency = switch (language) {
      AppLanguage.uzbek => 'so‘m',
      AppLanguage.russian => 'сум',
      AppLanguage.english => 'UZS',
    };
    return '$amount $currency';
  }
}

const sampleChatThreads = <ChatThread>[
  ChatThread(
    id: 'cobalt',
    title: AppText.cobaltTitle,
    category: ChatListingCategory.vehicles,
    preview: AppText.cobaltPreview,
    productImage: 'assets/images/chats/cobalt.jpg',
    avatarImage: 'assets/images/chats/aziz.jpg',
    sellerId: 'aziz',
    sellerName: 'Aziz',
    price: 125000000,
    time: '12:40',
    side: ChatSide.purchase,
    initiallyPinned: true,
    messages: [
      ChatMessage(
        id: 'cobalt-1',
        textKey: AppText.cobaltQuestion,
        outgoing: true,
        readByPeer: true,
        time: '12:35',
      ),
      ChatMessage(
        id: 'cobalt-2',
        textKey: AppText.cobaltGreeting,
        time: '12:39',
        unread: true,
      ),
      ChatMessage(
        id: 'cobalt-3',
        textKey: AppText.cobaltPreview,
        time: '12:40',
        unread: true,
      ),
    ],
  ),
  ChatThread(
    id: 'headlight',
    title: AppText.headlightTitle,
    category: ChatListingCategory.parts,
    preview: AppText.headlightPreview,
    productImage: 'assets/images/chats/headlight.jpg',
    avatarImage: 'assets/images/chats/autoparts.jpg',
    sellerId: 'autoparts',
    sellerName: 'AutoParts Tashkent',
    price: 850000,
    time: '11:25',
    side: ChatSide.purchase,
    initiallyPinned: true,
    messages: [
      ChatMessage(
        id: 'headlight-1',
        textKey: AppText.headlightQuestion,
        outgoing: true,
        readByPeer: true,
        time: '11:20',
      ),
      ChatMessage(
        id: 'headlight-2',
        textKey: AppText.headlightPreview,
        time: '11:25',
        unread: true,
      ),
    ],
  ),
  ChatThread(
    id: 'cobalt-white',
    title: AppText.cobaltTitle,
    category: ChatListingCategory.vehicles,
    preview: AppText.demoVisitLocation,
    productImage: 'assets/images/chats/cobalt.jpg',
    avatarImage: 'assets/images/chats/aziz.jpg',
    sellerId: 'jasur',
    sellerName: 'Jasur',
    price: 132000000,
    time: '11:08',
    side: ChatSide.purchase,
    messages: [
      ChatMessage(
        id: 'cobalt-white-1',
        textKey: AppText.demoVisitQuestion,
        outgoing: true,
        readByPeer: true,
        time: '11:00',
      ),
      ChatMessage(
        id: 'cobalt-white-2',
        textKey: AppText.demoVisitTomorrow,
        outgoing: true,
        readByPeer: true,
        time: '11:02',
      ),
      ChatMessage(
        id: 'cobalt-white-3',
        textKey: AppText.demoVisitTime,
        time: '11:07',
        unread: true,
      ),
      ChatMessage(
        id: 'cobalt-white-4',
        textKey: AppText.demoVisitLocation,
        time: '11:08',
        unread: true,
      ),
    ],
  ),
  ChatThread(
    id: 'kia-k5',
    title: AppText.kiaTitle,
    category: ChatListingCategory.vehicles,
    preview: AppText.kiaPreview,
    productImage: 'assets/images/chats/kia_k5.jpg',
    avatarImage: 'assets/images/chats/timur.jpg',
    sellerId: 'timur',
    sellerName: 'Timur',
    price: 365000000,
    time: '10:18',
    side: ChatSide.sale,
    messages: [
      ChatMessage(id: 'kia-k5-1', textKey: AppText.kiaQuestion, time: '10:10'),
      ChatMessage(
        id: 'kia-k5-2',
        textKey: AppText.kiaReply,
        outgoing: true,
        readByPeer: true,
        time: '10:15',
      ),
      ChatMessage(
        id: 'kia-k5-3',
        textKey: AppText.kiaPreview,
        time: '10:18',
        unread: true,
      ),
    ],
  ),
  ChatThread(
    id: 'oil-filter',
    title: AppText.oilFilterTitle,
    category: ChatListingCategory.parts,
    preview: AppText.demoDeliveryReply,
    productImage: 'assets/images/cart/oil_filter.jpg',
    sellerId: 'bekzod',
    sellerName: 'Bekzod Parts',
    price: 78000,
    time: '09:44',
    side: ChatSide.purchase,
    messages: [
      ChatMessage(
        id: 'oil-filter-1',
        textKey: AppText.demoFilterQuestion,
        outgoing: true,
        readByPeer: true,
        time: '09:36',
      ),
      ChatMessage(
        id: 'oil-filter-2',
        textKey: AppText.demoFilterFit,
        time: '09:38',
      ),
      ChatMessage(
        id: 'oil-filter-3',
        textKey: AppText.demoDeliveryQuestion,
        outgoing: true,
        readByPeer: true,
        time: '09:41',
      ),
      ChatMessage(
        id: 'oil-filter-4',
        textKey: AppText.demoDeliveryReply,
        time: '09:44',
        unread: true,
      ),
    ],
  ),
  ChatThread(
    id: 'gentra-headlight',
    title: AppText.headlightTitle,
    category: ChatListingCategory.parts,
    preview: AppText.demoPickupReady,
    productImage: 'assets/images/cart/cart_headlight.jpg',
    sellerId: 'sardor',
    sellerName: 'Sardor Garage',
    price: 790000,
    time: '09:15',
    side: ChatSide.purchase,
    messages: [
      ChatMessage(
        id: 'gentra-headlight-1',
        textKey: AppText.headlightQuestion,
        outgoing: true,
        readByPeer: true,
        time: '09:04',
      ),
      ChatMessage(
        id: 'gentra-headlight-2',
        textKey: AppText.headlightPreview,
        time: '09:07',
      ),
      ChatMessage(
        id: 'gentra-headlight-3',
        textKey: AppText.demoPhotoQuestion,
        outgoing: true,
        readByPeer: true,
        time: '09:10',
      ),
      ChatMessage(
        id: 'gentra-headlight-4',
        textKey: AppText.demoPhotoLater,
        time: '09:14',
        unread: true,
      ),
      ChatMessage(
        id: 'gentra-headlight-5',
        textKey: AppText.demoPickupReady,
        time: '09:15',
        unread: true,
      ),
    ],
  ),
  ChatThread(
    id: 'wheels',
    title: AppText.wheelsTitle,
    category: ChatListingCategory.parts,
    preview: AppText.wheelsPreview,
    productImage: 'assets/images/chats/wheels.jpg',
    avatarImage: 'assets/images/chats/malika.jpg',
    sellerId: 'malika',
    sellerName: 'Malika',
    price: 4500000,
    time: null,
    side: ChatSide.sale,
    messages: [
      ChatMessage(
        id: 'wheels-1',
        textKey: AppText.wheelsQuestion,
        time: '17:42',
      ),
      ChatMessage(
        id: 'wheels-2',
        textKey: AppText.wheelsReply,
        outgoing: true,
        readByPeer: true,
        time: '17:45',
      ),
      ChatMessage(
        id: 'wheels-3',
        textKey: AppText.wheelsPreview,
        time: '17:46',
      ),
    ],
  ),
  ChatThread(
    id: 'brake-pads',
    title: AppText.brakePadsTitle,
    category: ChatListingCategory.parts,
    preview: AppText.brakePadsPreview,
    productImage: 'assets/images/chats/brake_pads.jpg',
    avatarImage: 'assets/images/chats/autoparts.jpg',
    sellerId: 'autoparts',
    sellerName: 'AutoParts Tashkent',
    price: 320000,
    time: null,
    side: ChatSide.purchase,
    messages: [
      ChatMessage(
        id: 'brake-pads-1',
        textKey: AppText.brakePadsQuestion,
        outgoing: true,
        readByPeer: true,
        time: '16:00',
      ),
      ChatMessage(
        id: 'brake-pads-2',
        textKey: AppText.brakePadsPreview,
        time: '16:04',
      ),
    ],
  ),
  ChatThread(
    id: 'kia-black',
    title: AppText.kiaTitle,
    category: ChatListingCategory.vehicles,
    preview: AppText.demoViewReply,
    productImage: 'assets/images/chats/kia_k5.jpg',
    avatarImage: 'assets/images/chats/timur.jpg',
    sellerId: 'diyor',
    sellerName: 'Diyor',
    price: 348000000,
    time: null,
    side: ChatSide.purchase,
    messages: [
      ChatMessage(
        id: 'kia-black-1',
        textKey: AppText.demoServiceQuestion,
        outgoing: true,
        readByPeer: true,
        time: '15:36',
      ),
      ChatMessage(
        id: 'kia-black-2',
        textKey: AppText.demoServiceReply,
        time: '15:45',
      ),
      ChatMessage(
        id: 'kia-black-3',
        textKey: AppText.demoViewQuestion,
        outgoing: true,
        readByPeer: true,
        time: '15:47',
      ),
      ChatMessage(
        id: 'kia-black-4',
        textKey: AppText.demoViewReply,
        time: '15:50',
        unread: true,
      ),
    ],
  ),
];
