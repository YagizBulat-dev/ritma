import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/auth_gateway.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._repository, {DevAuthGateway? devGateway})
    : _devGateway = devGateway ?? DevAuthGateway(),
      super(const AuthLoading()) {
    _listenToProduction();
  }

  void _listenToProduction() {
    _subscription = _repository.authStateChanges.listen((user) {
      if (user != null) {
        emit(AuthAuthenticated(uid: user.uid, email: user.email));
      } else {
        emit(const AuthUnauthenticated());
      }
    }, onError: (Object _) => emit(const AuthUnauthenticated()));
  }

  final AuthGateway _repository;
  final DevAuthGateway _devGateway;
  StreamSubscription<AuthUser?>? _devSubscription;
  bool _isDevelopment = false;
  bool get isDevelopment => _isDevelopment;
  StreamSubscription<AuthUser?>? _subscription;

  Future<void> signIn({required String email, required String password}) async {
    await _leaveDevelopment();
    await _run(() => _repository.signIn(email: email, password: password));
  }

  Future<void> register({
    required String email,
    required String password,
  }) async {
    await _leaveDevelopment();
    await _run(() => _repository.register(email: email, password: password));
  }

  Future<void> devEnter() async {
    assert(() {
      _isDevelopment = true;
      return true;
    }());
    if (!_isDevelopment) {
      return;
    }
    await _subscription?.cancel();
    _subscription = null;
    await _devSubscription?.cancel();
    _devSubscription = _devGateway.authStateChanges.listen((user) {
      if (user != null) {
        emit(
          AuthAuthenticated(
            uid: user.uid,
            email: user.email,
            isDevelopment: true,
          ),
        );
      } else {
        emit(const AuthUnauthenticated());
      }
    });
    await _devGateway.enter();
  }

  Future<void> signOut() async {
    if (!_isDevelopment) return _repository.signOut();
    await _devGateway.signOut();
    await _leaveDevelopment();
  }

  Future<void> _leaveDevelopment() async {
    if (!_isDevelopment) return;
    _isDevelopment = false;
    await _devSubscription?.cancel();
    _devSubscription = null;
    _listenToProduction();
  }

  Future<void> _run(Future<void> Function() action) async {
    emit(const AuthLoading());
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      emit(AuthError(_friendlyMessage(error.code)));
    } catch (_) {
      emit(const AuthError('Bir şeyler ters gitti. Lütfen tekrar deneyin.'));
    }
  }

  String _friendlyMessage(String code) {
    switch (code) {
      case 'invalid-email':
        return 'E-posta adresi geçerli görünmüyor.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-posta veya şifre eşleşmedi. Tekrar deneyebilirsin.';
      case 'email-already-in-use':
        return 'Bu e-posta zaten kayıtlı. Giriş yapmayı deneyebilirsin.';
      case 'weak-password':
        return 'Şifre en az 6 karakter olmalı.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Biraz sonra tekrar dene.';
      case 'network-request-failed':
        return 'İnternet bağlantısı kurulamadı.';
      default:
        return 'İşlem tamamlanamadı. Lütfen tekrar deneyin.';
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _devSubscription?.cancel();
    await super.close();
  }
}
