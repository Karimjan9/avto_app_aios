import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

enum VehicleText {
  title('Mening avtomobilim', 'Мой автомобиль', 'My vehicle'),
  choose('Avtomobilni tanlang', 'Выберите автомобиль', 'Choose your vehicle'),
  hint(
    'Mos ehtiyot qismlarni topish uchun',
    'Чтобы находить подходящие запчасти',
    'Find parts that fit your vehicle',
  ),
  intro(
    'Marka, model, yil va motorni belgilang. Mos qismlarni katalogdan topamiz.',
    'Укажите марку, модель, год и двигатель. Найдём подходящие детали по каталогу.',
    'Choose the make, model, year and engine. We will find matching parts in the catalogue.',
  ),
  make('Marka', 'Марка', 'Make'),
  model('Model', 'Модель', 'Model'),
  year('Ishlab chiqarilgan yil', 'Год выпуска', 'Year'),
  engine('Motor', 'Двигатель', 'Engine'),
  select('Tanlang', 'Выберите', 'Select'),
  firstMake(
    'Avval markani tanlang',
    'Сначала выберите марку',
    'Choose a make first',
  ),
  firstModel(
    'Avval modelni tanlang',
    'Сначала выберите модель',
    'Choose a model first',
  ),
  firstYear(
    'Avval yilni tanlang',
    'Сначала выберите год',
    'Choose a year first',
  ),
  search('Qidirish', 'Поиск', 'Search'),
  noOptions(
    'Katalogda variantlar topilmadi',
    'В каталоге нет доступных вариантов',
    'No available options in the catalogue',
  ),
  noSearch('Hech narsa topilmadi', 'Ничего не найдено', 'No matches found'),
  save('Saqlash', 'Сохранить', 'Save'),
  saving('Saqlanmoqda…', 'Сохранение…', 'Saving…'),
  edit('O‘zgartirish', 'Изменить', 'Edit'),
  cancel('Bekor qilish', 'Отмена', 'Cancel'),
  remove('O‘chirish', 'Удалить', 'Remove'),
  removeTitle(
    'Avtomobilni o‘chirasizmi?',
    'Удалить автомобиль?',
    'Remove this vehicle?',
  ),
  removeHint(
    'Keyin boshqa avtomobilni qo‘shishingiz mumkin.',
    'Вы сможете добавить другой автомобиль позже.',
    'You can add another vehicle later.',
  ),
  local(
    'Avtomobil shu qurilmada saqlanadi.',
    'Автомобиль сохраняется на этом устройстве.',
    'Your vehicle is saved on this device.',
  ),
  storageError(
    'Avtomobil ma’lumotini o‘qib yoki saqlab bo‘lmadi. Qayta urinib ko‘ring.',
    'Не удалось прочитать или сохранить автомобиль. Попробуйте ещё раз.',
    'Could not read or save your vehicle. Please try again.',
  ),
  catalogError(
    'Katalogni yuklab bo‘lmadi. Internetni tekshirib, qayta urinib ko‘ring.',
    'Не удалось загрузить каталог. Проверьте подключение и повторите попытку.',
    'Could not load the catalogue. Check your connection and retry.',
  ),
  retry('Qayta urinish', 'Повторить', 'Retry'),
  parts('Mos ehtiyot qismlar', 'Подходящие запчасти', 'Compatible parts'),
  fits(
    'Avtomobilingizga mos keladi',
    'Подходит вашему автомобилю',
    'Fits your vehicle',
  ),
  fitHint(
    'Moslik tanlangan yil va motor uchun katalogda tasdiqlangan.',
    'Совместимость подтверждена каталогом для выбранных года и двигателя.',
    'Compatibility is recorded in the catalogue for the selected year and engine.',
  ),
  noParts(
    'Bu avtomobil uchun katalogda mos qismlar hali yo‘q.',
    'В каталоге пока нет подходящих деталей для этого автомобиля.',
    'There are no matching parts for this vehicle in the catalogue yet.',
  ),
  partsError(
    'Mos qismlarni yuklab bo‘lmadi.',
    'Не удалось загрузить подходящие детали.',
    'Could not load compatible parts.',
  ),
  more('Yana ko‘rsatish', 'Показать ещё', 'Show more'),
  offers('Sotuvchilar takliflari', 'Предложения продавцов', 'Seller offers'),
  viewOffers('Takliflarni ko‘rish', 'Смотреть предложения', 'View offers'),
  noOffers(
    'Bu detal uchun hozir faol e’lonlar yo‘q.',
    'Для этой детали пока нет активных объявлений.',
    'There are no active listings for this part yet.',
  ),
  reset('Tanlovni tozalash', 'Сбросить выбор', 'Reset selection'),
  resetTitle(
    'Saqlangan tanlovni tozalaysizmi?',
    'Сбросить сохранённый выбор?',
    'Reset the saved selection?',
  ),
  resetHint(
    'Saqlangan avtomobil ma’lumoti buzilgan. Faqat shu qurilmadagi avtomobil tanlovi o‘chiriladi; keyin uni qayta tanlashingiz mumkin.',
    'Сохранённые данные автомобиля повреждены. Будет удалён только выбор автомобиля на этом устройстве. Затем его можно выбрать заново.',
    'The saved vehicle data is damaged. Only the vehicle selection on this device will be removed. You can then choose it again.',
  ),
  offersError(
    'Takliflarni yuklab bo‘lmadi.',
    'Не удалось загрузить предложения.',
    'Could not load seller offers',
  ),
  demo('Sinov katalogi', 'Тестовый каталог', 'Demo catalogue'),
  photo('Foto yo‘q', 'Нет фото', 'No photo');

  const VehicleText(this.uz, this.ru, this.en);
  final String uz, ru, en;
  String of(BuildContext context) => switch (context.appLanguage) {
    AppLanguage.uzbek => uz,
    AppLanguage.russian => ru,
    AppLanguage.english => en,
  };
}
