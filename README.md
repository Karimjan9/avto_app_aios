# Avto

Android va iOS uchun Flutter ilovasi.

## Muhit

- Flutter **3.50.1 stable**, Dart **3.14.0** (shu versiyada tekshiriladi).
- Android **7.0 / API 24 va yuqori**; Android SDK 36, JDK 17 yoki undan yangi.
- iOS **15.0 va yuqori**; iOS build uchun macOS va Flutter bilan mos Xcode kerak.
- `pubspec.lock` faylini saqlang: boshqa kompyuter ham bir xil paketlarni oladi.

```sh
flutter doctor -v
flutter pub get
flutter analyze
flutter test
```

`test/mobile_platform_test.dart` Android va iOS rejimlarida birinchi ochilish,
saqlangan til, ortga qaytish va klaviatura ochilgandagi chatni tekshiradi.
Widget testlar haqiqiy qurilmada native plagin va o'rnatish sinovining o'rnini bosmaydi.

## Android

Telefonni USB debugging bilan ulang yoki emulyatorni ishga tushiring:

```sh
flutter devices
flutter run -d DEVICE_ID
flutter build apk --debug
```

Sinov APK: `build/app/outputs/flutter-apk/app-debug.apk`.
Asosiy manifestda internet ruxsati mavjud: HTTPS backend ulanishi release buildda
ham ishlashi uchun kerak. API manzili `API_BASE_URL` orqali beriladi, masalan
`flutter run --dart-define=API_BASE_URL=https://platform.buxoroavto.uz/api/v1`.
Haqiqiy telefonda kompyuterning `localhost` yoki Android emulyatorining `10.0.2.2`
manzilidan foydalanmang; tarqatiladigan build uchun telefon kira oladigan HTTPS
manzil kerak.

Tarqatish uchun o'zingizga tegishli doimiy upload keystore yarating, so'ng
`android/key.properties.example` faylidan `android/key.properties` nusxasini olib
kalit yo'li va parollarni kiriting. Nisbiy `storeFile` yo'li `android/` papkasidan
hisoblanadi. Kalit va parollar Git'ga qo'shilmaydi; ularni xavfsiz saqlang.

```sh
flutter build apk --release
flutter build appbundle --release
```

APK: `build/app/outputs/flutter-apk/app-release.apk`.
Google Play uchun AAB: `build/app/outputs/bundle/release/app-release.aab`.
Oddiy APK build qo'llab-quvvatlanadigan arxitekturalarni bitta faylga birlashtiradi.
Yangilanishlarda bir xil application ID (`uz.buxoroavto.avto_market`) va imzolash
kalitini saqlang; `pubspec.yaml` dagi `+` dan keyingi build raqamini oshiring.

Release kaliti sozlanmagan bo'lsa, build tushunarli xabar bilan to'xtaydi.
Faqat mahalliy release sinovi uchun PowerShell'da debug imzosiga aniq ruxsat berish mumkin:

```powershell
$env:AVTO_ALLOW_DEBUG_SIGNING = 'true'
try {
    flutter build apk --release
} finally {
    Remove-Item Env:AVTO_ALLOW_DEBUG_SIGNING
}
```

Bunday APK/AAB do'konga chiqarish uchun emas. Haqiqiy release kaliti bilan
imzolangan ilovaning ustiga debug kalitli APK yangilanish sifatida o'rnatilmaydi.

## iOS

Mac'da loyiha papkasida:

```sh
flutter pub get
flutter build ios --simulator
flutter build ios --release --no-codesign
open ios/Runner.xcworkspace
```

Loyiha Swift Package Manager orqali plaginlarni ulaydi; `shared_preferences`
iOS paketida privacy manifest mavjud. Generatsiya qilingan `ios/Flutter/ephemeral`
va `Generated.xcconfig` fayllarini Windows'dan ko'chirmang, Mac'da qayta yarating.

Xcode'da Runner → Signing & Capabilities orqali Apple Developer Team'ni tanlang.
Bundle ID: `uz.buxoroavto.avtoMarket`; uni Apple hisobingizda ro'yxatdan o'tkazing.
Simulator build va `--no-codesign` build iPhone'ga tarqatish uchun imzolangan IPA emas.

```sh
flutter run -d IPHONE_DEVICE_ID
flutter build ipa --release
```

IPA `build/ios/ipa/` ichida yaratiladi. TestFlight/App Store tarqatish uchun Apple
sertifikati va provisioning sozlamalari kerak. Windows muhitida iOS build va
iPhone'ga o'rnatish tasdiqlanmaydi.

## Qurilmada yakuniy sinov

Android va iPhone'da birinchi ochilishda tilni tanlang, ilovani butunlay yopib
qayta oching va til saqlanganini tekshiring. Filtrlarni ochib ortga qayting;
iPhone'da ekran chetidan surib qaytishni ham sinang. Chatda klaviatura ochib xabar
yozing; savatni o'zgartirib qayta oching. Kichik ekran, gorizontal holat va katta
matn sozlamalarida tugmalar ko'rinishi kerak. Yakunda aynan tarqatiladigan imzoli
buildni qurilmaga o'rnatib sinang.

Manbalar: [Android release](https://docs.flutter.dev/deployment/android),
[iOS release](https://docs.flutter.dev/deployment/ios),
[qo'llab-quvvatlanadigan platformalar](https://docs.flutter.dev/reference/supported-platforms).

## API va lokal kesh

Ilovaning `main()` kirish nuqtasi `MainApp(showLiveListings: true)` orqali
jonli katalog va qidiruvni yoqadi. `MainApp(showLiveListings: false)` mahalliy
ko'rinishni tekshirish uchun saqlangan: kategoriyalar va hudud tanlash ishlaydi,
lekin e'lon so'rovlari yuborilmaydi.

Bosh sahifada dvigatel, kuzov, shinalar va elektrika kategoriyalari hamda hudud
tanlash mavjud; tanlovlar umumiy filtrlar bilan saqlanadi. Ochilgan oxirgi
20 ta e'lon qurilmada saqlanadi va «Недавно просмотренные» qatorida ko'rsatiladi.
Katalog va qidiruv yurakchalari bitta saqlangan tanlanganlar ro'yxatini ishlatadi.

Jonli ekranlar yoqilganda asosiy sahifa `/api/v1/listings` dan 12 tadan e'lon yuklaydi; kartani bosish
`/api/v1/listings/{id}` tafsilotini ochadi. Qidiruv 300 ms kutadi, eski so'rov
javobi yangi qidiruv natijasini almashtirmaydi. Pastga tortish kesh muddatidan
qat'i nazar serverdan yangilaydi. `API_BASE_URL` standart qiymati
`https://platform.buxoroavto.uz/api/v1`.

| Ma'lumot | Yangi hisoblanadigan muddat | Internet ishlamasa maksimal yosh |
| --- | --- | --- |
| E'lonlar sahifasi | 1 daqiqa | 24 soat |
| E'lon tafsiloti | 15 soniya | 1 soat |
| Katalog API javobi | 24 soat | 7 kun |

Kesh RAM va `SharedPreferencesAsync` orqali qurilmada saqlanadi: ko'pi bilan
24 javob, jami 1 MiB UTF-8 JSON; bitta javob 256 KiB dan katta bo'lsa saqlanmaydi.
Kalit API manzili, yo'l va tartiblangan parametrlarni o'z ichiga oladi. Bir xil
parallel so'rov bitta HTTP chaqiruvga birlashtiriladi. Eskirgan javob avval
ko'rsatiladi, keyin serverdan yangilanadi; ekranda uning eskiligi belgilanadi.
404/403/422 kabi doimiy xatolar eskirgan ma'lumot bilan yashirilmaydi. 408/429,
5xx va tarmoq xatolarida muddati o'tmagan oxirgi javobdan foydalaniladi.
Kesh buzilishi yoki diskka yozish xatosi jonli yuklashga xalaqit bermaydi.

Til, filtrlar va tanlangan bo'lim qurilmada saqlanadi. Filtr nomlari va tarjimalar
ilovaning o'zida: har safar katalog so'rovi kerak emas. Savatning ketma-ket
o'zgarishlari 200 ms davomida birlashtiriladi; fon holatiga o'tishda va
controller yopilishida yozuv darhol boshlanadi. Preferences operatsion tizim
tomonidan asinxron yoziladi; majburan o'chirishda eng so'nggi o'zgarishning
saqlanishi kafolatlanmaydi. `showLiveListings: false` dizayn rejimida chat va
savat namuna ma'lumotlari bilan ishlaydi. Oddiy debug va release versiyalarida
chat, savat, akkaunt va buyurtmalar haqiqiy API orqali ishlaydi. Chat dizaynini
namunalar bilan ko'rish uchun `flutter run --dart-define=CHAT_PREVIEW=true`
buyrug'idan foydalaning.

Backend hozir auksion, yengil/yuk transport turi va qismlarga avtomobil
marka/model filtrini qo'llamaydi. Ular tanlansa tushuntirish ko'rsatiladi,
filtrlar yashirincha tashlab yuborilmaydi. Narx filtrlari `currency=UZS` bilan
yuboriladi. Hududlar backenddagi erkin matnli `region` maydoniga o'zbekcha
nom bilan moslanadi; ma'lumot kiritishda bir xil hudud nomlarini ishlating.

Rasmlar Flutter [ImageCache](https://api.flutter.dev/flutter/painting/ImageCache-class.html)
orqali boshqariladi: lokal atlaslar umumiy keshdan olinadi va ekran yopilganda
ularning faol havolalari bo'shatiladi. Server rasmlarida thumbnail va ekran
zichligiga mos decode o'lchami ishlatiladi. Rasm baytlari alohida diskka
keshlanmaydi; offline rejimda matnli e'lonlar saqlanadi, rasm joyida placeholder
chiqishi mumkin. Shaxsiy tokenlar yoki chatlar umumiy API keshiga yozilmaydi.

`test/marketplace_cache_test.dart`, `test/listings_section_test.dart`,
`test/filter_store_test.dart` va savat testlari kesh muddati, offline tiklash,
so'rovlarni birlashtirish, limitlar, qidiruv poygasi va lokal yozuvlarni tekshiradi.

## Sotuvchi bilan chat va buyurtmalar

E'lon tafsilotidagi «Написать продавцу» kirishni so'raydi va aynan shu e'lon
sotuvchisi bilan suhbat ochadi. Sotuvchi ID'sini server e'londan oladi.
Xabarda muallifning ismi va mavjud bo'lsa profil rasmi ko'rinadi. Server xabarni
qabul qilganda bitta belgi chiqadi. Suhbatdoshning `other_last_read_message_id`
qiymati shu xabar ID'siga yetganda ikkita belgi chiqadi.

Qog'oz qisqichi orqali e'lon kartochkasi, foto (JPEG, PNG, WebP), video
(MP4, M4V, MOV, WebM), audio (MP3, M4A, AAC, WAV, OGG, Opus, FLAC) va
hujjatlar (PDF, TXT, CSV, ZIP, Word, Excel, PowerPoint) yuboriladi.
Fayl hajmi 8 MiB gacha. Foydalanuvchi yuborishni oldindan tasdiqlaydi.
Audio chatda tinglanadi. Video, audio va hujjatlarni saqlash mumkin.
Server fayllarni yopiq saqlaydi va faqat shu suhbat qatnashchilariga beradi.
Ochiq suhbat va chat ro'yxati ekran faol bo'lganda yangilanadi. Xato bilan
yuborilmagan xabar qayta urinish uchun o'z UUID'sini saqlaydi.

Web, Android va iOS bitta API bilan ishlaydi. Har bir mobil login o'z tokenini
oladi. Qurilmadan chiqish faqat shu tokenni bekor qiladi. Ro'yxat va suhbat
bitta SSE ulanishidan foydalanadi. `me/conversations/stream` yangilanish haqida
xabar berganda, ilova `after_id` orqali yangi xabarlarni sahifalab oladi.
Oqim uzilsa, faol ekranlar har 4 soniyada tekshiradi va ulanish avtomatik
tiklanadi. Oqim ishlayotganda har 32 soniyada qo'shimcha tekshiruv bor.
Fon holatida oqim yopiladi. Ekran qayta ochilganda xabarlar yangilanadi.

Zapchast savati e'lonning o'z narxi, qoldig'i va sotuvchisini ishlatadi.
Buyurtma sotuvchi/filial/valyuta bo'yicha alohida tuziladi. Rasmiylashtirishdan
oldin e'lonlar serverdan yangilanadi: narx yoki mavjudlik o'zgarsa, yangi
ma'lumot ko'rsatiladi. Tasdiqlangan narx (`expected_unit_price`) va valyuta
(`expected_currency`) serverda qoldiqni bloklash bilan birga tekshiriladi;
mos kelmasa 409 qaytadi va qoldiq yechilmaydi. Faqat sotuvchi yoqqan yetkazish yoki olib ketish usuli
tanlanadi. Server qoldiqni bloklab tekshiradi va buyurtmani bir marta yaratadi.
Mashinalar savatga qo'shilmaydi; ular uchun sotuvchi bilan chat ochiladi.

Tarmoq uzilganda buyurtmaning aynan o'sha UUID va so'rov tanasi qayta
ishlatiladi. Kutilayotgan so'rov akkaunt va API manzili bo'yicha ajratilib,
secure storage'da saqlanadi. Savatning ochiq mahsulot ma'lumotlari preferences'da;
token, yetkazish manzili va telefon public katalog keshiga yozilmaydi. Chiqish
shaxsiy chat/buyurtma ko'rinishini tozalaydi. «Мои заказы» orqali haqiqiy
server holati va ruxsat berilgan bekor qilish amali mavjud.

Laravel serverida chat API ishlashi uchun platform kodini yangilagandan keyin
uning papkasida migratsiyani bajaring:

```sh
php artisan migrate --force
```

Chat uchun `2026_12_01_120000_create_marketplace_conversations.php`,
`2026_12_12_120000_index_chat_delivery.php` va profil rasmi uchun
`2026_12_12_130000_add_user_avatar_url.php` migratsiyalari kerak.
Serverning private storage papkasi yozish uchun ochiq bo'lishi kerak. Upload
uchun PHP `upload_max_filesize` kamida `8M`, `post_max_size` va proksi body limiti
esa multipart qo'shimchalarini ham sig'dirishi kerak. Serverdagi SSE xizmati
va Nginx sozlamalari `platform/deploy/README.md` faylida berilgan.

Android backup o'chirilgan; iOS uchun keychain entitlement hamda foto
ruxsati matnlari qo'shilgan. Galereya/ruxsatlar va iOS signing yakuniy qurilmada ham
tekshiriladi. Paket yo'riqnomalari:
[flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage),
[image_picker](https://pub.dev/packages/image_picker).

`commerce_api_test`, `commerce_navigation_test`, `chat_sync_test`, `live_chat_test`,
`live_chat_widget_test`, `chat_media_test` va live-order testlari sessiya almashishi,
sotuvchiga ulash, fayl yuborish va olish, o'qilganlik belgisi, takroriy so'rovlar
va checkout holatlarini sun'iy server javoblari bilan tekshiradi.
Testlar haqiqiy buyurtma yoki xabar yaratmaydi.

## Profil, sevimlilar va sotuvchi sahifasi

Qidiruv, katalog, e'lon tafsiloti va sotuvchi sahifasidagi yurakchalar bitta
ro'yxatga ulangan. Profilning «Избранное» bo'limi shu haqiqiy e'lonlarni ko'rsatadi;
o'chirish barcha ekranlarda darhol aks etadi. Sevimlilar qurilmada saqlanadi,
mehmon uchun ham ishlaydi, akkauntlar yoki qurilmalar orasida server orqali
sinxronlanmaydi. E'lonlar 20 tadan, bir paytda ko'pi bilan 4 so'rov bilan olinadi.
O'chirilgan e'lon va tarmoq xatosi alohida ko'rsatiladi; saqlangan ID avtomatik
o'chirilmaydi.

E'lon tafsilotidagi sotuvchi kartochkasi do'kon yoki shaxsiy sotuvchi sahifasini
ochadi. Do'kon `business_id`, shaxsiy sotuvchi esa `seller.id` bilan aniqlanadi:
ularning e'lonlari va baholari aralashmaydi. Ochiq manzil/filiallar, e'lonlar soni,
boshqa e'lonlar va serverdagi haqiqiy xaridor sharhlari ko'rsatiladi. Shaxsiy
sotuvchining joylashuvi faqat ochiq e'londagi shahardan olinadi.

Sharhni faqat shu do'kondan yakunlangan (`completed`) zapchast buyurtmasi bor
xaridor qoldiradi; har buyurtmaga bitta sharh. Sotuvchi va do'kon xodimlari o'z
do'koniga baho bera olmaydi. Baholar serverda hisoblanadi, sharhsiz do'konga
sun'iy reyting qo'yilmaydi. Mashina va shaxsiy savdoda yakunlangan xaridni
tasdiqlovchi tizim yo'qligi sababli ularga tasdiqlangan sharh yozilmaydi.

Platform kodini chiqarishda `php artisan migrate --force` yangi
`2026_12_02_120000_create_seller_reviews.php` migratsiyasini ham bajaradi.
API va backend tekshiruvlari: `../platform/docs/seller-profiles-reviews.md`.
Frontend testlari: `favorites_page_test`, `seller_profile_test` va
`seller_favorites_navigation_test`. Lokal testlar haqiqiy sharh yubormaydi.

## Profil: «Мой автомобиль»

Profil kartochkasidan marka → model → yil → motor tanlanadi. Tanlov katalogdagi
aniq variant ID va yil bilan shu qurilmada saqlanadi; qayta ochilganda tiklanadi.
Saqlangan avtomobilni almashtirish yoki tasdiqlab o'chirish mumkin. Bu bosqichda
akkauntlar/qurilmalar orasida sinxronlash yo'q; backend migratsiyasi kerak emas.
Saqlangan variant API manzili bo'yicha ajratiladi: turli serverlardagi bir xil
ID'lar aralashmaydi.

Marka, model, avlod va motorlar mavjud `/api/v1/catalog/vehicles/*` API'laridan
olinadi. Yillar avlodning amal qilish oralig'idan tanlanadi. Yuqoridagi tanlov
o'zgarsa, unga bog'liq keyingi tanlovlar tozalanadi. Katalogda yo'q avtomobil yoki
motor taxmin qilinmaydi, tarmoq xatosida qayta urinish ko'rsatiladi.

Profil ichidagi mos detallar `/parts?vehicle_variant_id=ID&year=YEAR` orqali
server tasdiqlagan fitment asosida olinadi. Faqat shu natijalarga
«Подходит вашему автомобилю» belgisi beriladi; nomdagi marka/model bilan
taqqoslash ishlatilmaydi. Mahsulotdan `/parts/{id}/offers` sotuvchi takliflari,
undan mavjud e'lon sahifasi ochiladi. Moslik natijalari uchun eski keshga
qaytilmaydi. Bosh sahifa va qidiruv filtrlariga avtomatik o'zgarish kiritilmaydi.

2026-12-02 holatida jonli katalogda Chevrolet Onix 2022 va Tracker 2023
demo variantlari bor. Demo nomlari saqlanadi; haqiqiy to'liq moslik qamrovi uchun
katalogni tekshirilgan avtomobillar va detal fitmentlari bilan to'ldirish kerak.
