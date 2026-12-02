// Email and password login.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/palette.dart';
import '../../core/wallet_card.dart';
import '../../data/api.dart';
import 'auth_cubit.dart';

class LoginPage extends StatefulWidget {
  const new({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _slow = false;
  Timer? _slowTimer;

  @override
  void dispose() {
    _slowTimer?.cancel();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    _slowTimer?.cancel();
    setState(() => _slow = false);
    _slowTimer = Timer(
      const Duration(seconds: 5),
      () => mounted ? setState(() => _slow = true) : null,
    );
    context.read<AuthCubit>().login(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final noBaseUrl = context.read<Api>().client.baseUrl.isEmpty;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Palette.surface,
      body: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          final error = noBaseUrl ? 'API_BASE_URL not set' : state.error;
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              // Jade panel; the form sheet below overlaps its bottom edge.
              WalletCard(
                radius: 0,
                padding: EdgeInsets.fromLTRB(
                  24,
                  MediaQuery.paddingOf(context).top + 56,
                  24,
                  64,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Palette.heroBar,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      "Know what's left\nto spend, every day.",
                      style: text.headlineMedium?.copyWith(
                        color: Colors.white,
                        height: 1.1,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Log in with your messaging app account.',
                      style: text.bodyLarge?.copyWith(color: Palette.heroText),
                    ),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -28),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                  decoration: const BoxDecoration(
                    color: Palette.surface,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          hintText: 'name@example.com',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) =>
                            state.busy || noBaseUrl ? null : _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            tooltip: _obscure
                                ? 'Show password'
                                : 'Hide password',
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 18,
                              color: Palette.over,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                error,
                                style: const TextStyle(
                                  color: Palette.over,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: state.busy || noBaseUrl ? null : _submit,
                        child: state.busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text('Log in'),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        state.busy && _slow ? 'Waking up server…' : 'First login can take up to a minute while the server wakes up.',
                        textAlign: TextAlign.center,
                        style: text.bodySmall?.copyWith(color: Palette.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
