import 'package:firebase_auth/firebase_auth.dart';

import 'auth_gateway.dart';

/// Firebase Auth üzerinden email/password kimlik doğrulama erişimi.
///
/// [AuthGateway] soyutlamasının Firebase gerçeklemesi: Firebase `User`
/// tiplerini hafif [AuthUser]'a eşler, böylece UI/cubit katmanı firebase_auth'a
/// bağımlı kalmaz.
class AuthRepository implements AuthGateway {
  AuthRepository({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AuthUser?> get authStateChanges =>
      _auth.authStateChanges().map(_toAuthUser);

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _toAuthUser(credential.user)!;
  }

  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _toAuthUser(credential.user)!;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  AuthUser? _toAuthUser(User? user) =>
      user == null ? null : AuthUser(uid: user.uid, email: user.email);
}
