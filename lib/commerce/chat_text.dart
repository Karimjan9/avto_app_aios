import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

enum ChatText {
  title('Chatlar', 'Чаты', 'Chats'),
  login('Kirish', 'Войти', 'Sign in'),
  loginHint(
    'Sotuvchi bilan yozishish uchun hisobingizga kiring.',
    'Войдите, чтобы написать продавцу.',
    'Sign in to message the seller.',
  ),
  empty(
    'Hozircha suhbatlar yo‘q',
    'Пока нет переписок',
    'No conversations yet',
  ),
  emptyHint(
    'E’lonni oching va sotuvchiga yozing. Suhbat shu yerda ko‘rinadi.',
    'Откройте объявление и напишите продавцу. Переписка появится здесь.',
    'Open a listing and contact its seller. Your conversation will appear here.',
  ),
  error(
    'Yuklab bo‘lmadi. Qayta urinib ko‘ring.',
    'Не удалось загрузить. Попробуйте ещё раз.',
    'Could not load. Please try again.',
  ),
  retry('Qayta urinish', 'Повторить', 'Retry'),
  more('Yana yuklash', 'Загрузить ещё', 'Load more'),
  earlier('Oldingi xabarlar', 'Ранние сообщения', 'Earlier messages'),
  message('Xabar yozing', 'Напишите сообщение', 'Write a message'),
  send('Yuborish', 'Отправить', 'Send'),
  photo('Foto', 'Фото', 'Photo'),
  listing('E’lon', 'Объявление', 'Listing'),
  share('E’lonni yuborish', 'Поделиться объявлением', 'Share listing'),
  sending('Yuborilmoqda…', 'Отправляется…', 'Sending…'),
  failed('Yuborilmadi', 'Не отправлено', 'Not sent'),
  remove('O‘chirish', 'Удалить', 'Remove'),
  cancel('Bekor qilish', 'Отмена', 'Cancel'),
  attach('Foto yuborish', 'Отправить фото', 'Send a photo'),
  photoSize(
    'Foto 8 MB dan oshmasin.',
    'Фото должно быть не больше 8 МБ.',
    'Photos must be 8 MB or smaller.',
  ),
  photoFormat(
    'JPEG, PNG yoki WebP formatidagi foto tanlang.',
    'Выберите фото JPEG, PNG или WebP.',
    'Choose a JPEG, PNG or WebP photo.',
  ),
  photoError(
    'Fotoni ochib bo‘lmadi.',
    'Не удалось открыть фото.',
    'Could not open the photo.',
  ),
  emptyMessages(
    'Sotuvchiga savol bering yoki foto yuboring.',
    'Задайте продавцу вопрос или отправьте фото.',
    'Ask the seller a question or send a photo.',
  ),
  refresh('Yangilash', 'Обновить', 'Refresh'),
  close('Yopish', 'Закрыть', 'Close'),
  privatePhoto('Suhbatdagi foto', 'Фото в переписке', 'Conversation photo');

  const ChatText(this.uz, this.ru, this.en);
  final String uz, ru, en;
  String of(BuildContext context) => switch (context.appLanguage) {
    AppLanguage.uzbek => uz,
    AppLanguage.russian => ru,
    AppLanguage.english => en,
  };
}
