import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

enum SellerText {
  seller('Sotuvchi', 'Продавец', 'Seller'),
  shop('Do‘kon', 'Магазин', 'Shop'),
  privateSeller('Xususiy sotuvchi', 'Частный продавец', 'Private seller'),
  listings('E’lonlar', 'Объявления', 'Listings'),
  otherListings('Boshqa e’lonlar', 'Другие объявления', 'Other listings'),
  sellerListings(
    'Sotuvchining boshqa e’lonlari',
    'Другие объявления продавца',
    'More listings from this seller',
  ),
  noOtherListings(
    'Sotuvchida hozircha boshqa e’lonlar yo‘q',
    'У продавца пока нет других объявлений',
    'This seller has no other listings yet',
  ),
  reviews('Sharhlar', 'Отзывы', 'Reviews'),
  about('Sotuvchi haqida', 'О продавце', 'About the seller'),
  address('Manzil', 'Адрес', 'Address'),
  branches('Filiallar', 'Филиалы', 'Branches'),
  phone('Telefon', 'Телефон', 'Phone'),
  call('Sotuvchiga qo‘ng‘iroq qilish', 'Позвонить продавцу', 'Call seller'),
  noPhone(
    'Telefon raqami mavjud emas',
    'Номер телефона недоступен',
    'Phone number unavailable',
  ),
  dialerUnavailable(
    'Telefon ilovasini ochib bo‘lmadi',
    'Не удалось открыть приложение для звонков',
    'Could not open the phone app',
  ),
  copyPhone('Telefonni nusxalash', 'Скопировать телефон', 'Copy phone'),
  copied('Nusxalandi', 'Скопировано', 'Copied'),
  noAddress(
    'Ochiq manzil ko‘rsatilmagan',
    'Публичный адрес не указан',
    'No public address provided',
  ),
  noReviews('Hozircha sharhlar yo‘q', 'Пока нет отзывов', 'No reviews yet'),
  noListings(
    'Hozircha faol e’lonlar yo‘q',
    'Пока нет активных объявлений',
    'No active listings yet',
  ),
  verified('Xarid tasdiqlangan', 'Покупка подтверждена', 'Verified purchase'),
  verifiedHint(
    'Sharhni faqat yakunlangan buyurtma xaridori qoldirishi mumkin.',
    'Отзыв может оставить только покупатель завершённого заказа.',
    'Only a buyer with a completed order can leave a review.',
  ),
  privateReviewHint(
    'Bu sotuvchi bilan tasdiqlangan xaridlar uchun sharhlar hozircha mavjud emas.',
    'Отзывы о подтверждённых покупках у этого продавца пока недоступны.',
    'Verified purchase reviews are not available for this seller yet.',
  ),
  ownShop(
    'O‘z do‘koningizga sharh qoldira olmaysiz.',
    'Нельзя оставить отзыв своему магазину.',
    'You cannot review your own shop.',
  ),
  alreadyReviewed(
    'Yakunlangan xaridlaringizga sharh qoldirgansiz.',
    'Вы уже оставили отзывы о завершённых покупках.',
    'You have already reviewed your completed purchases.',
  ),
  writeReview('Sharh yozish', 'Написать отзыв', 'Write a review'),
  login('Kirish', 'Войти', 'Sign in'),
  loginHint(
    'Xarid qilgan hisobingiz orqali kiring.',
    'Войдите в аккаунт, с которого оформляли заказ.',
    'Sign in with the account used for your purchase.',
  ),
  purchase('Yakunlangan buyurtma', 'Завершённый заказ', 'Completed order'),
  rate('Baholang', 'Ваша оценка', 'Your rating'),
  comment(
    'Xaridingiz haqida yozing',
    'Расскажите о покупке',
    'Tell us about your purchase',
  ),
  submit('Yuborish', 'Отправить', 'Submit'),
  submitting('Yuborilmoqda…', 'Отправляется…', 'Submitting…'),
  submitted(
    'Sharhingiz saqlandi',
    'Ваш отзыв сохранён',
    'Your review was saved',
  ),
  required(
    'Baho va sharhni kiriting.',
    'Укажите оценку и напишите отзыв.',
    'Choose a rating and write a review.',
  ),
  reviewFailed(
    'Sharh saqlanmadi. Qayta urinib ko‘ring.',
    'Отзыв не сохранён. Попробуйте ещё раз.',
    'Your review was not saved. Please try again.',
  ),
  duplicate(
    'Bu buyurtmaga sharh allaqachon qoldirilgan.',
    'Отзыв об этом заказе уже оставлен.',
    'This order has already been reviewed.',
  ),
  noLongerEligible(
    'Bu xarid uchun sharh qoldirib bo‘lmaydi. Buyurtmalarni yangilang.',
    'Этот заказ сейчас недоступен для отзыва. Обновите список заказов.',
    'This purchase is no longer available to review. Refresh your orders.',
  ),
  error(
    'Yuklab bo‘lmadi. Qayta urinib ko‘ring.',
    'Не удалось загрузить. Попробуйте ещё раз.',
    'Could not load. Please try again.',
  ),
  unavailable(
    'Sotuvchi sahifasi mavjud emas',
    'Страница продавца недоступна',
    'Seller page unavailable',
  ),
  retry('Qayta urinish', 'Повторить', 'Retry'),
  more('Yana ko‘rsatish', 'Показать ещё', 'Show more'),
  refresh('Yangilash', 'Обновить', 'Refresh'),
  cached(
    'Saqlangan ma’lumotlar ko‘rsatilmoqda. Yangilash uchun internetni tekshiring.',
    'Показаны сохранённые данные. Проверьте подключение для обновления.',
    'Showing saved information. Check your connection to refresh.',
  ),
  close('Yopish', 'Закрыть', 'Close');

  const SellerText(this.uz, this.ru, this.en);
  final String uz, ru, en;
  String of(BuildContext context) => switch (context.appLanguage) {
    AppLanguage.uzbek => uz,
    AppLanguage.russian => ru,
    AppLanguage.english => en,
  };
}
