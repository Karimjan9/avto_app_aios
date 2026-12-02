import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

enum FavoritesText {
  device(
    'Shu qurilmada saqlanadi. Bosh sahifa, qidiruv va profildagi sevimlilar umumiy.',
    'Сохраняется на этом устройстве. Избранное общее для главной, поиска и профиля.',
    'Saved on this device. Home, search, and profile share the same favorites.',
  ),
  empty(
    'Sevimlilaringiz shu yerda bo‘ladi',
    'Здесь будет ваше избранное',
    'Your favorites will appear here',
  ),
  emptyHint(
    'Yoqtirgan mashina yoki avto qism yonidagi yurakchani bosing.',
    'Нажмите на сердечко у понравившейся машины или запчасти.',
    'Tap the heart on a car or part you like.',
  ),
  browse('Katalogga o‘tish', 'Перейти в каталог', 'Browse catalogue'),
  listing('E’lon', 'Объявление', 'Listing'),
  unavailable(
    'E’lon olib tashlangan yoki hozir mavjud emas.',
    'Объявление удалено или сейчас недоступно.',
    'This listing was removed or is currently unavailable.',
  ),
  network(
    'E’lonni yuklab bo‘lmadi. Internetni tekshiring va qayta urining.',
    'Не удалось загрузить объявление. Проверьте соединение и повторите.',
    'Could not load the listing. Check your connection and retry.',
  ),
  cached(
    'Saqlangan nusxa · Narx va mavjudlikni yangilang',
    'Сохранённая копия · Обновите цену и наличие',
    'Saved copy · Refresh price and availability',
  ),
  refresh('Yangilash', 'Обновить', 'Refresh'),
  retry('Qayta urinish', 'Повторить', 'Retry'),
  more('Yana ko‘rsatish', 'Показать ещё', 'Show more'),
  parts('Avto qismlar', 'Автозапчасти', 'Auto parts'),
  cars('Mashinalar', 'Машины', 'Cars'),
  loading('Yuklanmoqda', 'Загрузка', 'Loading');

  const FavoritesText(this.uz, this.ru, this.en);
  final String uz, ru, en;
  String of(BuildContext context) => switch (context.appLanguage) {
    AppLanguage.uzbek => uz,
    AppLanguage.russian => ru,
    AppLanguage.english => en,
  };
}
