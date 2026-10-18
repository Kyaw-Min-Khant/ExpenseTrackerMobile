import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/api_client.dart';
import 'core/palette.dart';
import 'data/api.dart';
import 'features/auth/auth_cubit.dart';
import 'features/auth/login_page.dart';
import 'features/auth/session_store.dart';
import 'features/shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = Api(
    ApiClient(
      baseUrl: const String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'https://messaging-socket-n24e.vercel.app',
      ),
    ),
  );
  final auth = AuthCubit(api, SessionStore())..start();
  runApp(App(api: api, auth: auth));
}

ThemeData _theme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.accent,
    brightness: brightness,
  ).copyWith(primary: light ? Palette.accent : null);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: light ? Palette.bg : null,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Palette.surface : null,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
  );
}

final _navigator = GlobalKey<NavigatorState>();

class App extends StatelessWidget {
  const new({super.key, required this.api, required this.auth});

  final Api api;
  final AuthCubit auth;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider.value(
      value: api,
      child: BlocProvider.value(
        value: auth,
        // A logout (including a forced one on 401) closes any pushed page, sheet, or dialog.
        child: BlocListener<AuthCubit, AuthState>(
          listenWhen: (a, b) =>
              a.status == AuthStatus.loggedIn &&
              b.status == AuthStatus.loggedOut,
          listener: (_, _) =>
              _navigator.currentState?.popUntil((r) => r.isFirst),
          child: MaterialApp(
            navigatorKey: _navigator,
            title: 'Expense Tracker',
            theme: _theme(Brightness.light),
            darkTheme: _theme(Brightness.dark),
            home: BlocBuilder<AuthCubit, AuthState>(
              buildWhen: (a, b) => a.status != b.status,
              builder: (context, state) => switch (state.status) {
                AuthStatus.unknown => const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
                AuthStatus.loggedOut => const LoginPage(),
                AuthStatus.loggedIn => Shell(email: state.email ?? ''),
              },
            ),
          ),
        ),
      ),
    );
  }
}
