import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

enum HomeText {
  leasing('Lizing', 'Лизинг', 'Leasing'),
  auctions('Auksionlar', 'Аукционы', 'Auctions'),
  showroom('Salondan', 'Из салона', 'Showrooms'),
  listings('E’lonlar', 'Объявления', 'Listings'),
  orders('Buyurtmalar', 'Заказы', 'Orders'),
  brakes('Tormozlar', 'Тормоза', 'Brakes'),
  suspension('Osma', 'Подвеска', 'Suspension'),
  electrical('Elektr jihozlari', 'Электрика', 'Electrical'),
  filters('Filtrlar', 'Фильтры', 'Filters'),
  filterSearch('filtr', 'фильтр', 'filter'),
  body('Kuzov', 'Кузов', 'Body'),
  newItems('Yangi', 'Новые', 'New'),
  used('B/u', 'Б/у', 'Used'),
  arrivals('Yangi e’lonlar', 'Новые объявления', 'New arrivals'),
  moreCars('Yana avtomobillar', 'Ещё автомобили', 'More cars'),
  moreParts('Yana avto qismlar', 'Ещё запчасти', 'More parts'),
  auctionBanner('Auksiondan avtomobillar', 'Авто с аукциона', 'Auction cars'),
  maintenance(
    'Texnik xizmat uchun',
    'Детали для обслуживания',
    'Maintenance essentials',
  ),
  soon('Tez kunda', 'Скоро', 'Coming soon'),
  serviceSoon(
    'Bu bo‘limda takliflar tez orada paydo bo‘ladi.',
    'Предложения в этом разделе появятся позже.',
    'Offers in this section will be available later.',
  ),
  all('Barchasi', 'Все', 'View all'),
  empty('Hozircha e’lonlar yo‘q', 'Пока нет объявлений', 'No listings yet'),
  emptyHint(
    'Boshqa bo‘limni tanlang yoki filtrlarni o‘zgartiring.',
    'Выберите другой раздел или измените фильтры.',
    'Choose another section or adjust your filters.',
  ),
  close('Yopish', 'Закрыть', 'Close'),
  sum('so‘m', 'сум', 'UZS');

  const HomeText(this.uz, this.ru, this.en);
  final String uz, ru, en;
  String of(BuildContext context) => switch (context.appLanguage) {
    AppLanguage.uzbek => uz,
    AppLanguage.russian => ru,
    AppLanguage.english => en,
  };
}
