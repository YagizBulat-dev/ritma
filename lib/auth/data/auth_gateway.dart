library;

import 'dart:async';

/// Auth erişiminin soyut yüzeyi.
///
/// [AuthCubit] ve profil ekranı Firebase'e doğrudan bağlanmaz; yalnızca bu
/// arayüze bağımlı kalır. Üretimde [AuthRepository] (Firebase Auth) bu arayüzü
/// gerçekler, testlerde ise fake ile değiştirilir. Kullanıcı görünümü hafif
/// [AuthUser]'dır — böylece UI/cubit katmanı firebase_auth tiplerinden
/// yalıtılır (sosyal/görünürlük özelliklerinde bu arayüz genişletilebilir).

/// Firebase'den bağımsız hafif kullanıcı görünümü (uid + e-posta).
class AuthUser {
  const AuthUser({required this.uid, this.email});

  final String uid;
  final String? email;
}

abstract interface class AuthGateway {
  /// Oturum durumu akışı (giriş/çıkış değişikliklerinde yayın yapar).
  Stream<AuthUser?> get authStateChanges;

  /// Şu anki oturum açmış kullanıcı; yoksa null.
  AuthUser? get currentUser;

  Future<AuthUser> signIn({required String email, required String password});

  Future<AuthUser> register({required String email, required String password});

  Future<void> signOut();
}

class DevAuthGateway implements AuthGateway {
  AuthUser? _user;
  final _controller = StreamController<AuthUser?>.broadcast();
  @override
  Stream<AuthUser?> get authStateChanges async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _user;
  Future<AuthUser> enter() async {
    _user = const AuthUser(uid: 'debug-local-user', email: 'dev@local.invalid');
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }

  @override
  Future<AuthUser> signIn({required String email, required String password}) =>
      throw UnsupportedError('Debug gateway parola kabul etmez.');
  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) => throw UnsupportedError('Debug gateway kayıt oluşturmaz.');
}
