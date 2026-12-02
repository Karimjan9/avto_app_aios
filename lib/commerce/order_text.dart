import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import 'commerce_api.dart';
import 'order_models.dart';

enum OrderText {
  cart('Savat', 'Корзина', 'Cart'),
  orders('Buyurtmalar', 'Заказы', 'Orders'),
  empty('Savatingiz bo‘sh', 'Корзина пока пуста', 'Your cart is empty'),
  emptyHint(
    'Katalogdan kerakli avto qismlarni qo‘shing. Mashina uchun sotuvchiga yozing.',
    'Добавьте нужные запчасти из каталога. По автомобилям свяжитесь с продавцом.',
    'Add parts from the catalogue. For cars, contact the seller.',
  ),
  browse('Katalogga o‘tish', 'Перейти в каталог', 'Browse catalogue'),
  seller('Do‘kon', 'Магазин', 'Store'),
  checkout('Rasmiylashtirish', 'Оформить заказ', 'Checkout'),
  selected('Tanlangan mahsulotlar', 'Выбранные товары', 'Selected items'),
  eachSeller(
    'Har bir do‘kon uchun buyurtma alohida tasdiqlanadi.',
    'Заказ каждого магазина подтверждается отдельно.',
    'Confirm each store’s order separately.',
  ),
  contactSeller('Sotuvchiga yozish', 'Написать продавцу', 'Contact seller'),
  remove('O‘chirish', 'Удалить', 'Remove'),
  increase('Miqdorni oshirish', 'Увеличить количество', 'Increase quantity'),
  decrease('Miqdorni kamaytirish', 'Уменьшить количество', 'Decrease quantity'),
  stock('Mavjud', 'В наличии', 'In stock'),
  delivery('Yetkazish', 'Доставка', 'Delivery'),
  pickup('Olib ketish', 'Самовывоз', 'Pickup'),
  fulfillment(
    'Qanday olasiz?',
    'Как получить заказ?',
    'How would you like to receive it?',
  ),
  recipient('Qabul qiluvchining ismi', 'Имя получателя', 'Recipient name'),
  phone('Telefon raqami', 'Номер телефона', 'Phone number'),
  address('Yetkazish manzili', 'Адрес доставки', 'Delivery address'),
  phoneHint('+998901234567', '+998901234567', '+998901234567'),
  required(
    'Bu maydonni to‘ldiring',
    'Заполните это поле',
    'Complete this field',
  ),
  phoneInvalid(
    'Raqamni + va mamlakat kodi bilan kiriting',
    'Введите номер с + и кодом страны',
    'Enter + and the country code',
  ),
  review('Buyurtmani tekshiring', 'Проверьте заказ', 'Review your order'),
  total('Mahsulotlar summasi', 'Сумма товаров', 'Items subtotal'),
  deliveryTerms(
    'Yetkazish narxi va vaqtini sotuvchi bilan aniqlashtiring.',
    'Стоимость и срок доставки уточните у продавца.',
    'Confirm delivery cost and timing with the seller.',
  ),
  confirm('Buyurtmani tasdiqlash', 'Подтвердить заказ', 'Confirm order'),
  changed(
    'Narx yoki mavjudlik yangilandi. Buyurtmani qayta tekshiring.',
    'Цена или наличие изменились. Проверьте заказ ещё раз.',
    'Price or availability changed. Review the updated order.',
  ),
  unavailable(
    'Bu mahsulot hozir mavjud emas.',
    'Товар сейчас недоступен.',
    'This item is currently unavailable.',
  ),
  stockIssue(
    'Tanlangan miqdor omborda yo‘q. Savatda miqdorni kamaytiring.',
    'Недостаточно товара. Уменьшите количество в корзине.',
    'Not enough stock. Reduce the cart quantity.',
  ),
  fulfillmentIssue(
    'Bu mahsulotlar uchun umumiy olish usuli yo‘q.',
    'Для этих товаров нет общего способа получения.',
    'These items have no shared fulfillment method.',
  ),
  groupChanged(
    'Sotuvchi, filial yoki valyuta o‘zgardi. Savatga qayting.',
    'Продавец, филиал или валюта изменились. Вернитесь в корзину.',
    'Seller, branch, or currency changed. Return to the cart.',
  ),
  ownListing(
    'O‘z mahsulotingizga buyurtma bera olmaysiz.',
    'Нельзя заказать собственный товар.',
    'You cannot order your own listing.',
  ),
  backCart('Savatga qaytish', 'Вернуться в корзину', 'Return to cart'),
  pending(
    'Oldingi so‘rov javobi aniqlanmoqda',
    'Уточняем результат предыдущего запроса',
    'Checking your previous request',
  ),
  pendingHint(
    'Aloqa uzilgan bo‘lishi mumkin. Tekshiruv aynan shu buyurtma so‘rovini davom ettiradi.',
    'Соединение могло прерваться. Проверка продолжит тот же запрос заказа.',
    'The connection may have been interrupted. Checking resumes the same order request.',
  ),
  retryPending(
    'Tekshirish va davom ettirish',
    'Проверить и продолжить',
    'Check and continue',
  ),
  refresh('Yangilash', 'Обновить', 'Refresh'),
  retry('Qayta urinish', 'Повторить', 'Retry'),
  noOrders('Hali buyurtmalar yo‘q', 'Пока нет заказов', 'No orders yet'),
  noOrdersHint(
    'Rasmiylashtirilgan buyurtmalar va ularning holati shu yerda ko‘rinadi.',
    'Здесь появятся оформленные заказы и их статусы.',
    'Placed orders and their status will appear here.',
  ),
  more('Yana yuklash', 'Загрузить ещё', 'Load more'),
  order('Buyurtma', 'Заказ', 'Order'),
  status('Holat', 'Статус', 'Status'),
  statusPending(
    'Tasdiq kutilmoqda',
    'Ожидает подтверждения',
    'Awaiting confirmation',
  ),
  statusConfirmed('Tasdiqlandi', 'Подтверждён', 'Confirmed'),
  statusReady('Tayyor', 'Готов к получению', 'Ready for collection'),
  statusCompleted('Yakunlandi', 'Завершён', 'Completed'),
  statusCancelled('Bekor qilindi', 'Отменён', 'Cancelled'),
  cancel('Buyurtmani bekor qilish', 'Отменить заказ', 'Cancel order'),
  cancelQuestion(
    'Buyurtma bekor qilinsinmi?',
    'Отменить этот заказ?',
    'Cancel this order?',
  ),
  keep('Buyurtmani saqlash', 'Оставить заказ', 'Keep order'),
  created(
    'Buyurtma sotuvchiga yuborildi',
    'Заказ отправлен продавцу',
    'Your order was sent to the seller',
  ),
  login('Hisobga kirish', 'Войти в аккаунт', 'Sign in'),
  loginHint(
    'Buyurtmalarni ko‘rish va rasmiylashtirish uchun hisobga kiring.',
    'Войдите, чтобы оформлять и просматривать заказы.',
    'Sign in to place and view orders.',
  ),
  network(
    'Serverga ulanib bo‘lmadi. Internetni tekshiring va qayta urining.',
    'Не удалось связаться с сервером. Проверьте соединение и повторите.',
    'Could not reach the server. Check your connection and retry.',
  ),
  storage(
    'Savatni saqlab bo‘lmadi. Qayta urining.',
    'Не удалось сохранить корзину. Повторите.',
    'Could not save the cart. Retry.',
  ),
  secureStorage(
    'Buyurtma so‘rovini xavfsiz saqlab bo‘lmadi. Qayta urining.',
    'Не удалось безопасно сохранить запрос заказа. Повторите.',
    'Could not securely save the order request. Retry.',
  ),
  selection(
    'Bitta buyurtma uchun 1–20 turdagi mahsulot tanlang.',
    'Выберите от 1 до 20 товаров для одного заказа.',
    'Select 1–20 different items for one order.',
  ),
  cartChanged(
    'Savat o‘zgardi. Mahsulotlarni qayta tekshiring.',
    'Корзина изменилась. Проверьте товары ещё раз.',
    'Your cart changed. Review it again.',
  ),
  conflict(
    'Mavjudlik yoki buyurtma holati o‘zgardi. Ma’lumotni yangilang.',
    'Наличие или статус заказа изменились. Обновите данные.',
    'Stock or order status changed. Refresh the details.',
  ),
  invalid(
    'Ma’lumotlarni va tanlangan olish usulini tekshiring.',
    'Проверьте данные и выбранный способ получения.',
    'Check the details and fulfillment method.',
  ),
  busy('Amal bajarilmoqda', 'Выполняем запрос', 'Request in progress');

  const OrderText(this.uz, this.ru, this.en);
  final String uz, ru, en;
  String inLanguage(AppLanguage language) => switch (language) {
    AppLanguage.uzbek => uz,
    AppLanguage.russian => ru,
    AppLanguage.english => en,
  };
}

extension OrderTranslation on BuildContext {
  String ot(OrderText text) => text.inLanguage(appLanguage);
  String orderError(Object error) {
    if (error is CommerceException) {
      if (error.isUnauthorized) return ot(OrderText.loginHint);
      if (error.statusCode == 409) return ot(OrderText.conflict);
      if ([403, 404, 410].contains(error.statusCode)) {
        return ot(OrderText.unavailable);
      }
      if (error.statusCode == 422) return ot(OrderText.invalid);
    }
    if (error is OrderFlowException) {
      return ot(switch (error.code) {
        'auth' || 'session' => OrderText.loginHint,
        'busy' => OrderText.busy,
        'selection' => OrderText.selection,
        'cartChanged' => OrderText.cartChanged,
        'delivery' => OrderText.invalid,
        'pending' || 'pendingMissing' => OrderText.pendingHint,
        'secureStorage' => OrderText.secureStorage,
        _ => OrderText.network,
      });
    }
    return ot(OrderText.network);
  }

  String orderStatus(String status) => ot(switch (status) {
    'pending' => OrderText.statusPending,
    'confirmed' => OrderText.statusConfirmed,
    'ready' => OrderText.statusReady,
    'completed' => OrderText.statusCompleted,
    'cancelled' => OrderText.statusCancelled,
    _ => OrderText.status,
  });
  String orderIssue(OrderCheckIssue issue) => ot(switch (issue) {
    OrderCheckIssue.unavailable => OrderText.unavailable,
    OrderCheckIssue.stock => OrderText.stockIssue,
    OrderCheckIssue.fulfillment => OrderText.fulfillmentIssue,
    OrderCheckIssue.groupChanged => OrderText.groupChanged,
    OrderCheckIssue.ownListing => OrderText.ownListing,
  });
}
