import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

enum ChatFilter {
  all(AppText.all),
  purchases(AppText.purchases),
  sales(AppText.sales);

  const ChatFilter(this.label);

  final AppText label;
}

enum ChatSide { purchase, sale }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.time,
    this.textKey,
    this.text,
    this.outgoing = false,
  }) : assert((textKey == null) != (text == null));

  final String id;
  final AppText? textKey;
  final String? text;
  final bool outgoing;
  final String time;

  String textFor(AppLanguage language) =>
      textKey?.inLanguage(language) ?? text!;
}

class ChatThread {
  const ChatThread({
    required this.id,
    required this.title,
    required this.preview,
    required this.productImage,
    required this.avatarImage,
    required this.sellerName,
    required this.price,
    required this.time,
    required this.side,
    required this.unreadCount,
    required this.messages,
  });

  final String id;
  final AppText title;
  final AppText preview;
  final String productImage;
  final String avatarImage;
  final String sellerName;
  final int price;

  /// A null time represents a conversation last active yesterday.
  final String? time;
  final ChatSide side;
  final int unreadCount;
  final List<ChatMessage> messages;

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
    preview: AppText.cobaltPreview,
    productImage: 'assets/images/chats/cobalt.jpg',
    avatarImage: 'assets/images/chats/aziz.jpg',
    sellerName: 'Aziz',
    price: 125000000,
    time: '12:40',
    side: ChatSide.purchase,
    unreadCount: 2,
    messages: [
      ChatMessage(
        id: 'cobalt-1',
        textKey: AppText.cobaltQuestion,
        outgoing: true,
        time: '12:35',
      ),
      ChatMessage(
        id: 'cobalt-2',
        textKey: AppText.cobaltGreeting,
        time: '12:39',
      ),
      ChatMessage(
        id: 'cobalt-3',
        textKey: AppText.cobaltPreview,
        time: '12:40',
      ),
    ],
  ),
  ChatThread(
    id: 'headlight',
    title: AppText.headlightTitle,
    preview: AppText.headlightPreview,
    productImage: 'assets/images/chats/headlight.jpg',
    avatarImage: 'assets/images/chats/autoparts.jpg',
    sellerName: 'AutoParts Tashkent',
    price: 850000,
    time: '11:25',
    side: ChatSide.purchase,
    unreadCount: 1,
    messages: [
      ChatMessage(
        id: 'headlight-1',
        textKey: AppText.headlightQuestion,
        outgoing: true,
        time: '11:20',
      ),
      ChatMessage(
        id: 'headlight-2',
        textKey: AppText.headlightPreview,
        time: '11:25',
      ),
    ],
  ),
  ChatThread(
    id: 'kia-k5',
    title: AppText.kiaTitle,
    preview: AppText.kiaPreview,
    productImage: 'assets/images/chats/kia_k5.jpg',
    avatarImage: 'assets/images/chats/timur.jpg',
    sellerName: 'Timur',
    price: 365000000,
    time: '10:18',
    side: ChatSide.sale,
    unreadCount: 0,
    messages: [
      ChatMessage(id: 'kia-k5-1', textKey: AppText.kiaQuestion, time: '10:10'),
      ChatMessage(
        id: 'kia-k5-2',
        textKey: AppText.kiaReply,
        outgoing: true,
        time: '10:15',
      ),
      ChatMessage(id: 'kia-k5-3', textKey: AppText.kiaPreview, time: '10:18'),
    ],
  ),
  ChatThread(
    id: 'wheels',
    title: AppText.wheelsTitle,
    preview: AppText.wheelsPreview,
    productImage: 'assets/images/chats/wheels.jpg',
    avatarImage: 'assets/images/chats/malika.jpg',
    sellerName: 'Malika',
    price: 4500000,
    time: null,
    side: ChatSide.sale,
    unreadCount: 0,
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
    preview: AppText.brakePadsPreview,
    productImage: 'assets/images/chats/brake_pads.jpg',
    avatarImage: 'assets/images/chats/autoparts.jpg',
    sellerName: 'AutoParts Tashkent',
    price: 320000,
    time: null,
    side: ChatSide.purchase,
    unreadCount: 0,
    messages: [
      ChatMessage(
        id: 'brake-pads-1',
        textKey: AppText.brakePadsQuestion,
        outgoing: true,
        time: '16:00',
      ),
      ChatMessage(
        id: 'brake-pads-2',
        textKey: AppText.brakePadsPreview,
        time: '16:04',
      ),
    ],
  ),
];
