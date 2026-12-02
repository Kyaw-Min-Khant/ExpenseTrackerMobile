// Login, logout, and the saved session.
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../../data/api.dart';
import 'session_store.dart';

enum AuthStatus { unknown, loggedOut, loggedIn }

class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.email,
    this.busy = false,
    this.error,
  });

  final AuthStatus status;
  final String? email;
  final bool busy;
  final String? error;
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this.api, this.store) : super(const AuthState()) {
    api.client.onUnauthorized = logout;
  }

  final Api api;
  final SessionStore store;

  Future<void> start() async {
    final ({String token, String email})? session;
    try {
      session = await store.read();
    } catch (_) {
      return emit(const AuthState(status: AuthStatus.loggedOut));
    }
    if (session == null) {
      return emit(const AuthState(status: AuthStatus.loggedOut));
    }
    api.client.token = session.token;
    emit(AuthState(status: AuthStatus.loggedIn, email: session.email));
  }

  Future<void> login(String email, String password) async {
    final typed = email.trim();
    emit(const AuthState(status: AuthStatus.loggedOut, busy: true));
    try {
      final r = await api.login(typed, password);
      final userEmail = r.email ?? typed;
      await store.save(r.token, userEmail);
      debugPrint('AuthCubit.login: saved session for $r');
      api.client.token = r.token;
      emit(AuthState(status: AuthStatus.loggedIn, email: userEmail));
    } catch (e) {
      debugPrint('AuthCubit.login error: $e');
      emit(AuthState(status: AuthStatus.loggedOut, error: errorText(e)));
    }
  }

  Future<void> logout() async {
    await store.clear();
    api.client.token = null;
    if (!isClosed) emit(const AuthState(status: AuthStatus.loggedOut));
  }
}
