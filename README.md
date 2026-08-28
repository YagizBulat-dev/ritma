# Ritma

Ritma, alışkanlıkları sakin ve baskısız bir ritimle takip etmeye odaklanan Flutter uygulamasıdır.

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
