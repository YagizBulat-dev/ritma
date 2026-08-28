import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/auth/bloc/auth_cubit.dart';
import 'package:ritma/auth/bloc/auth_state.dart';
import 'package:ritma/auth/data/auth_gateway.dart';

void main() {
  test('dev çıkışından sonra Firebase akışını yeniden dinler', () async {
    final production = _FakeAuthGateway();
    final cubit = AuthCubit(production);
    await Future<void>.delayed(Duration.zero);

    await cubit.devEnter();
    expect(cubit.isDevelopment, isTrue);
    expect(
      cubit.state,
      const AuthAuthenticated(
        uid: 'debug-local-user',
        email: 'dev@local.invalid',
        isDevelopment: true,
      ),
    );

    await cubit.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.isDevelopment, isFalse);
    expect(cubit.state, const AuthUnauthenticated());

    production.emit(
      const AuthUser(uid: 'firebase-user', email: 'user@test.dev'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      cubit.state,
      const AuthAuthenticated(uid: 'firebase-user', email: 'user@test.dev'),
    );

    await cubit.close();
    await production.close();
  });

  test(
    'dev oturumundayken normal giriş güvenle Firebase akışına döner',
    () async {
      final production = _FakeAuthGateway();
      final cubit = AuthCubit(production);
      await cubit.devEnter();

      await cubit.signIn(email: 'normal@test.dev', password: 'secret');
      await Future<void>.delayed(Duration.zero);

      expect(cubit.isDevelopment, isFalse);
      expect(
        cubit.state,
        const AuthAuthenticated(
          uid: 'signed-in-user',
          email: 'normal@test.dev',
        ),
      );

      await cubit.close();
      await production.close();
    },
  );
}

class _FakeAuthGateway implements AuthGateway {
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  @override
  Stream<AuthUser?> get authStateChanges async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _user;

  void emit(AuthUser? user) {
    _user = user;
    _controller.add(user);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final user = AuthUser(uid: 'signed-in-user', email: email);
    emit(user);
    return user;
  }

  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) => signIn(email: email, password: password);

  @override
  Future<void> signOut() async => emit(null);

  Future<void> close() => _controller.close();
}
