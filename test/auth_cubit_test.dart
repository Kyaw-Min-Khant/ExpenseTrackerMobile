import 'package:expensetracker/core/api_client.dart';
import 'package:expensetracker/data/api.dart';
import 'package:expensetracker/features/auth/auth_cubit.dart';
import 'package:expensetracker/features/auth/session_store.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeStore extends SessionStore {
  FakeStore([this.saved]);
  ({String token, String email})? saved;

  @override
  Future<({String token, String email})?> read() async => saved;
  @override
  Future<void> save(String token, String email) async => saved = (token: token, email: email);
  @override
  Future<void> clear() async => saved = null;
}

class FakeApi extends Api {
  FakeApi() : super(ApiClient(baseUrl: 'https://gw.test'));
  Object result = (token: 'jwt', email: null);

  @override
  Future<({String token, String? email})> login(String email, String password) async {
    final r = result;
    if (r is ApiException) throw r;
    return r as ({String token, String? email});
  }
}

void main() {
  test('start with saved session → loggedIn, client.token set, email restored', () async {
    final api = FakeApi();
    final cubit = AuthCubit(api, FakeStore((token: 't', email: 'a@b.c')));
    await cubit.start();
    expect(cubit.state.status, AuthStatus.loggedIn);
    expect(cubit.state.email, 'a@b.c');
    expect(api.client.token, 't');
  });

  test('start without session → loggedOut', () async {
    final cubit = AuthCubit(FakeApi(), FakeStore());
    await cubit.start();
    expect(cubit.state.status, AuthStatus.loggedOut);
  });

  test('login success → saved, loggedIn; email falls back to typed (trimmed)', () async {
    final api = FakeApi();
    final store = FakeStore();
    final cubit = AuthCubit(api, store);
    await cubit.login('  a@b.c ', 'pw');
    expect(cubit.state.status, AuthStatus.loggedIn);
    expect(cubit.state.email, 'a@b.c');
    expect(cubit.state.busy, isFalse);
    expect(store.saved, (token: 'jwt', email: 'a@b.c'));
    expect(api.client.token, 'jwt');
  });

  test('login ApiException → loggedOut with error, busy false', () async {
    final api = FakeApi()..result = const ApiException(401, 'Invalid email or password');
    final cubit = AuthCubit(api, FakeStore());
    await cubit.login('a@b.c', 'bad');
    expect(cubit.state.status, AuthStatus.loggedOut);
    expect(cubit.state.error, 'Invalid email or password');
    expect(cubit.state.busy, isFalse);
  });

  test('onUnauthorized → loggedOut, store cleared, client.token null', () async {
    final api = FakeApi();
    final store = FakeStore((token: 't', email: 'a@b.c'));
    final cubit = AuthCubit(api, store);
    await cubit.start();
    api.client.onUnauthorized!();
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.status, AuthStatus.loggedOut);
    expect(store.saved, isNull);
    expect(api.client.token, isNull);
  });
}
