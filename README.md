# Ritma

Ritma, alışkanlıkları sakin ve baskısız bir ritimle takip etmeye odaklanan Flutter uygulamasıdır. Kodun çalışan ana akışı; Firebase Authentication ile giriş yapıp günlük/hafta içi/özel gün seçimli alışkanlıklar oluşturmayı, bugün için tek dokunuşla check-in yapmayı, güne isteğe bağlı not bırakmayı ve 30 günlük tutarlılık skoru ile ısı haritasını görmeyi sağlar. Projede ayrıca GPS ile koşu/yürüyüş/bisiklet kaydı, harita ve metrik özetleri içeren bir aktivite modülü de bulunur.

## Özellikler

- **Kimlik doğrulama:** E-posta/şifre ile giriş ve kayıt (Firebase Auth). Yalnızca debug derlemesinde görünen "Dev giriş" seçeneği, Firebase yerine süreç-içi `DevHabitRepository` ile çalışır.
- **Alışkanlıklar:** Günlük, hafta içi (`weekdays`) veya özel gün seçimli alışkanlıklar; ekleme, düzenleme, silme ve isim doğrulama (trim, boş olamaz, en fazla 60 karakter, aynı kullanıcıda tekil ad kontrolü).
- **Bugün ekranı:** Bugün için planlı alışkanlıkların hızlı check-in'i, güne isteğe bağlı 280 karakterlik not (`completedAt == null` notlu gün anlamına gelir).
- **İstatistikler:** 30 günlük tutarlılık skoru (`consistency_score_calculator`), ısı haritası ve alışkanlık bazlı istatistikler.
- **Onboarding:** İlk girişten sonra tek seferlik tanıtım ekranı ("Başla").
- **Profil:** Kullanıcı bilgileri ve çıkış.
- **Aktivite/metrik modülü:** `geolocator` ile konum takibi (`location_tracking_service`), `flutter_map` haritası (`activity_map_view`), koşu/yürüş/bisiklet kaydı (`RecordingScreen`), aktivite listesi/detayı, mesafe/süre/tempo/kalori hesaplamaları (`metrics/*_calculator.dart`). Aktivite sekmesinden ve ana sayfa düğmelerinden erişilir.

## Ekranlar

| Ekran | Dosya | Durum |
|---|---|---|
| Giriş / Kayıt | `lib/auth/presentation/screens/auth_screen.dart` | Erişilebilir |
| Onboarding | `lib/features/onboarding/presentation/screens/onboarding_screen.dart` | İlk giriş sonrası |
| Bugün | `lib/features/habits/presentation/screens/today_screen.dart` | Sekme 1 |
| Alışkanlıklar | `lib/features/habits/presentation/screens/habits_screen.dart` | Sekme 2 |
| Alışkanlık detayı / formu | `lib/features/habits/presentation/screens/habit_detail_screen.dart`, `habit_form_screen.dart` | Navigasyonla |
| İstatistikler | `lib/features/habits/presentation/screens/statistics_screen.dart` | Sekme 4 |
| Profil | `lib/profile/presentation/screens/profile_screen.dart` | Sekme 5 |
| Aktivite ana sayfası | `lib/home/presentation/screens/home_screen.dart` | Sekme 3 (Aktivite) |
| Kayıt ekranı | `lib/activity/presentation/screens/recording_screen.dart` | Hızlı başlatma ile |
| Aktivite listesi / detayı | `lib/activity/presentation/screens/activity_list_screen.dart`, `activity_detail_screen.dart` | AppBar düğmesi / listeden |
| Metrikler | `lib/metrics/presentation/screens/metrics_screen.dart` | AppBar düğmesi |

## Mimari

```
lib/
├── main.dart, app.dart        # Firebase init, MultiBlocProvider, RootScreen, MainShell sekmeleri
├── firebase_options.dart
├── auth/                      # AuthCubit, AuthRepository, AuthScreen
├── features/habits/           # model, Firestore/Dev repository, HabitsCubit, Today/Habits/Stats ekranları
│   └── domain/                # tutarlılık skoru, check-in kuralları (saf mantık)
├── features/onboarding/
├── activity/                  # ActivityCubit, RecordingCubit, repository (Hive/store), modeller,
│                              # konum takibi, harita ve metrik widget'ları
├── metrics/                   # saf hesaplayıcılar: mesafe, süre, tempo/hız, kalori, ritim, özet
├── home/                      # aktivite ana sayfası (ActivityCubit ile)
└── core/theme/
```

- **Durum yönetimi:** `flutter_bloc` (`AuthCubit`, `HabitsCubit`, `ActivityCubit`, `RecordingCubit`).
- **Veri katmanı:** Firestore (`FirebaseHabitRepository`) ve Firestore dışı hızlı geliştirme için bellek-içi `DevHabitRepository`. Aktivite kayıtları yerel depoda tutulur.
- **Yönlendirme:** `MaterialApp` + `RootScreen`; oturum durumuna göre `AuthScreen` / `OnboardingScreen` / `MainShell` (IndexedStack + NavigationBar: Bugün, Alışkanlıklar, Aktivite, İstatistikler, Profil).
- **Firebase:** Firebase Auth + Cloud Firestore; kurallar `firestore.rules`, dağıtım eşlemesi `firebase.json`.

### Önemli bağımlılıklar

| Paket | Sürüm | Kullanım |
|---|---|---|
| `flutter_bloc`, `equatable` | ^9.1.0 / ^2.0.5 | Durum yönetimi |
| `firebase_core`, `firebase_auth`, `cloud_firestore` | ^3.8.0 / ^5.3.3 / ^5.5.0 | Kimlik ve veri |
| `fl_chart` | ^0.70.2 | Grafikler |
| `geolocator`, `flutter_map`, `latlong2` | ^14.0.3 / ^8.3.1 / ^0.10.1 | Aktivite konum/harita |
| `google_fonts`, `intl`, `uuid` | — | Yardımcılar |

### Testler

31 test dosyası vardır: `test/activity/**` (cubit, modeller, konum, ekran/widget testleri), `test/auth`, `test/features/habits/**` (check-in, repository, tutarlılık, not, cubit), `test/home`, `test/metrics/**` (hesaplayıcılar), `test/profile`.

```bash
flutter test
flutter analyze
```

## Çalıştırma

Flutter SDK kurulu bir ortamda:

```bash
flutter pub get
flutter run
```

## Debug geliştirme girişi

Giriş ekranındaki geliştirme girişini yalnızca debug oturumlarında kullanın. Bu giriş, Firebase yerine süreç-içi `DevHabitRepository` ile çalışır; uygulama yeniden başladığında bu veriler silinir. Normal giriş Firebase Authentication ve Firestore kullanır.

## Firebase kurulumu ve kurallar

1. Firebase projesini seçin ve Android için `android/app/google-services.json` dosyasının yapılandırıldığını doğrulayın.
2. Gerekirse yapılandırmayı yeniden üretmek için `flutterfire configure` çalıştırın; çıktı `lib/firebase_options.dart` dosyasını günceller.
3. Firebase CLI ile oturum açıp doğru projeyi seçtikten sonra Firestore kurallarını dağıtın:

```bash
firebase deploy --only firestore:rules
```

Kurallar `firestore.rules`, dağıtım eşlemesi ise `firebase.json` içindedir. Canlıya almadan önce Firebase Console'da Authentication sağlayıcılarının da etkin olduğundan emin olun.

## Alışkanlık veri sözleşmeleri

- Alışkanlık adı yeni kayıtlarda ve ad değişikliklerinde trimlenir, boş olamaz ve en fazla 60 karakterdir. 60 karakter sınırından önce oluşmuş, boş olmayan uzun legacy adlar okunmaya ve adı değiştirilmeden diğer alanları güncellenmeye devam eder.
- Aynı kullanıcıdaki duplicate ad kontrolü istemci tarafındadır. Mevcut düz belge modeli korunmuştur; eşzamanlı iki istemcinin aynı adı aynı anda oluşturmasını sunucu tarafında atomik olarak engellemez.
- Check-in `date` alanı canonical UTC gün başlangıcıdır (`00:00:00.000000000Z`). Uygulama yazarken tarihi `CheckIn.toMap` içinde canonical hale getirir; Firestore Rules ise `hours()`, `minutes()`, `seconds()` ve `nanos()` bileşenlerinin sıfır olduğunu doğrular. Belge kimliği de rules ve repository tarafından `userId_habitId_yyyy-MM-dd` biçiminde doğrulanır/üretilir. `CheckIn.fromMap`, saat içeren veya yerel/non-UTC tarihleri sessizce normalize etmez; veri bozulmasını görünür kılmak için kontrollü `FormatException` fırlatır. Legacy veri gerekiyorsa okuma sırasında gizli fallback yerine ayrı ve bilinçli bir migration uygulanmalıdır.
- Gün notu trimlenir ve en fazla 280 karakterdir. `completedAt == null`, tamamlanmamış/boş geçen ama not bırakılmış günü temsil eder. Boş not kaydedildiğinde tamamlanmış check-in korunur; tamamlanmamış notes-only belge ise silinir.
- Habit silme işlemi cascade delete yapmaz; o habite ait mevcut check-in belgeleri geçmiş/veri saklama kararı verilene kadar yetim kalabilir. Sahibi yetim check-in'i okumaya ve silmeye devam edebilir; ancak ilişkili habit artık bulunmadığı için Firestore Rules bu belgeyi güncellemeye izin vermez ve aynı habit için yeni check-in oluşturulamaz. Temizlik gerekiyorsa ayrı, bilinçli ve yetkili bir bakım/migration işlemi uygulanmalıdır.

## Bilinen Durumlar / Notlar

- **Aktivite modülü:** `MainShell`'de Bugün, Alışkanlıklar, **Aktivite**, İstatistikler ve Profil sekmeleri bulunur. `Aktivite` sekmesi `HomeScreen`'i açar; `HomeScreen` AppBar'ındaki düğmelerle `MetricsScreen` (Metrikler) ve `ActivityListScreen` (Tüm Aktiviteler) ekranlarına, hızlı başlatma ve kayıt listesiyle `RecordingScreen`/`ActivityDetailScreen` ekranlarına ulaşılır.
- **Hero etiketleri:** `TodayScreen` ve `HabitsScreen`'deki `FloatingActionButton`'lar `IndexedStack` içinde aynı anda yaşadığından farklı `heroTag` değerleri kullanır; böylece sayfa geçişlerinde Hero çakışması oluşmaz.
- **Konum izni:** `AndroidManifest.xml` içinde `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` ve `INTERNET` izinleri tanımlıdır (aktivite modülü için).
- **Dev giriş:** Yalnızca debug amaçlıdır, veriler kalıcı değildir.

## Kalite komutları

```bash
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
```

## Gradle ve Java 24+ native access

Android build'i Gradle 9.1.0 kullanır. Java 24 ve sonrasında Gradle'ın birlikte
getirdiği `native-platform` kitaplığının yerel kütüphane yüklemesi, native access
açık değilse `java.lang.System::load` restricted access uyarısı üretir. Bu uyarı
uygulama kodundan veya bir Android native bağımlılığından kaynaklanmaz ve mevcut
build'i tek başına başarısız yapmaz; gelecekteki Java sürümlerinde bu erişimin
engellenebilmesi nedeniyle proje Gradle JVM'lerinde
`--enable-native-access=ALL-UNNAMED` etkinleştirilmiştir.

Ayar hem Gradle daemon JVM'i için `android/gradle.properties` içinde hem de uyarı
daemon başlamadan önce Gradle wrapper JVM'inde oluşabildiği için
`android/gradlew` ve `android/gradlew.bat` içinde bulunur. Kullanıcının global
`~/.gradle/gradle.properties` dosyasında değişiklik gerekmez. Gradle wrapper
yeniden üretilirse wrapper scriptlerindeki bu proje ayarının korunduğunu kontrol
edin.
