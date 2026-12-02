import 'package:flutter/widgets.dart';

import '../l10n/app_strings.dart';
import '../l10n/app_language.dart';

enum CommerceText {
  signIn('Kirish', 'Войти', 'Sign in'),
  signUp('Ro‘yxatdan o‘tish', 'Создать аккаунт', 'Create account'),
  signOut('Chiqish', 'Выйти', 'Sign out'),
  authTitle('Akkauntingiz', 'Ваш аккаунт', 'Your account'),
  authHint(
    'Sotuvchiga yozish va buyurtma berish uchun kiring.',
    'Войдите, чтобы написать продавцу и оформить заказ.',
    'Sign in to contact sellers and place orders.',
  ),
  name('Ism', 'Имя', 'Name'),
  email('Email', 'Email', 'Email'),
  password('Parol', 'Пароль', 'Password'),
  confirmPassword('Parolni takrorlang', 'Повторите пароль', 'Repeat password'),
  passwordHint(
    'Kamida 8 belgi: harflar va raqamlar.',
    'Не менее 8 символов: буквы и цифры.',
    'At least 8 characters with letters and numbers.',
  ),
  requiredField('Maydonni to‘ldiring', 'Заполните поле', 'Complete this field'),
  invalidEmail('Emailni tekshiring', 'Проверьте email', 'Check your email'),
  passwordMismatch(
    'Parollar mos kelmadi',
    'Пароли не совпадают',
    'Passwords do not match',
  ),
  loginError(
    'Email yoki parolni tekshiring.',
    'Проверьте email и пароль.',
    'Check your email and password.',
  ),
  registerError(
    'Ma’lumotlarni tekshiring. Bu email band bo‘lishi mumkin.',
    'Проверьте данные. Возможно, этот email уже занят.',
    'Check your details. This email may already be registered.',
  ),
  networkError(
    'Ulanib bo‘lmadi. Qayta urinib ko‘ring.',
    'Не удалось подключиться. Попробуйте ещё раз.',
    'Could not connect. Please try again.',
  ),
  unavailable(
    'Hozir mavjud emas. Qayta urinib ko‘ring.',
    'Сейчас недоступно. Попробуйте ещё раз.',
    'Currently unavailable. Try again.',
  ),
  myOrders('Buyurtmalarim', 'Мои заказы', 'My orders'),
  contactSeller('Sotuvchiga yozish', 'Написать продавцу', 'Contact seller'),
  addToCart('Savatga qo‘shish', 'В корзину', 'Add to cart'),
  addedToCart('Savatga qo‘shildi', 'Добавлено в корзину', 'Added to cart'),
  openCart('Savatni ochish', 'Открыть корзину', 'Open cart'),
  seller('Sotuvchi', 'Продавец', 'Seller'),
  ownListing(
    'Bu sizning e’loningiz',
    'Это ваше объявление',
    'This is your listing',
  ),
  noStock(
    'Hozir omborda yo‘q',
    'Сейчас нет в наличии',
    'Currently out of stock',
  ),
  discussDelivery(
    'Yetkazishni sotuvchi bilan kelishing',
    'Уточните получение у продавца',
    'Arrange collection with the seller',
  ),
  inStock('Omborda', 'В наличии', 'In stock'),
  sessionOnly(
    'Kirish faqat shu sessiya uchun saqlandi.',
    'Вход сохранён только на эту сессию.',
    'Signed in for this session only.',
  ),
  close('Yopish', 'Закрыть', 'Close'),
  retry('Qayta urinish', 'Повторить', 'Try again');

  const CommerceText(this.uz, this.ru, this.en);
  final String uz, ru, en;
  String of(BuildContext context) => switch (context.appLanguage) {
    AppLanguage.uzbek => uz,
    AppLanguage.russian => ru,
    AppLanguage.english => en,
  };
}
