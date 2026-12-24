/// Sign-in / create-account screen.
library;

import 'package:flutter/material.dart';

import 'api.dart';

/// Credentials go to [onSubmit] once; the password controller is cleared as
/// soon as an attempt finishes and is never logged or persisted.
class LoginPage extends StatefulWidget {
  /// Returns null on success, otherwise why it failed.
  final Future<AuthFailure?> Function(
      {required bool register,
      required String username,
      required String name,
      required String password}) onSubmit;
  final String? notice;
  const LoginPage({super.key, required this.onSubmit, this.notice});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _name = TextEditingController();
  final _pass = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _user.dispose();
    _name.dispose();
    _pass.dispose();
    super.dispose();
  }

  static String _message(AuthFailure f) => switch (f) {
        AuthFailure.badCredentials => 'Invalid username or password.',
        AuthFailure.usernameTaken => 'That username is already taken.',
        AuthFailure.invalidInput => 'Some details were not accepted.',
        AuthFailure.unreachable => 'Cannot reach the server.',
      };

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final failure = await widget.onSubmit(
        register: _register,
        username: _user.text.trim(),
        name: _name.text.trim(),
        password: _pass.text);
    _pass.clear();
    if (mounted) {
      setState(() {
        _busy = false;
        _error = failure == null ? null : _message(failure);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.menu_book, size: 64),
                    const SizedBox(height: 8),
                    Text('Bookstore',
                        textAlign: TextAlign.center,
                        style: text.headlineMedium),
                    const SizedBox(height: 24),
                    if (_register) ...[
                      TextFormField(
                        key: const ValueKey('name'),
                        controller: _name,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                            labelText: 'Full name',
                            border: OutlineInputBorder()),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      key: const ValueKey('username'),
                      controller: _user,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                          labelText: 'Username', border: OutlineInputBorder()),
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (s.isEmpty) return 'Required';
                        if (_register &&
                            !RegExp(r'^[A-Za-z0-9_.-]{3,32}$').hasMatch(s)) {
                          return '3-32 letters, digits, . _ -';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('password'),
                      controller: _pass,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                          labelText: 'Password', border: OutlineInputBorder()),
                      validator: (v) {
                        if (v == null || v.isEmpty) return 'Required';
                        if (_register && v.length < 8) {
                          return 'At least 8 characters';
                        }
                        return null;
                      },
                    ),
                    if (_error != null || widget.notice != null) ...[
                      const SizedBox(height: 16),
                      Text(_error ?? widget.notice!,
                          key: const ValueKey('auth-error'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const ValueKey('submit'),
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_register ? 'Create account' : 'Sign in'),
                    ),
                    TextButton(
                      key: const ValueKey('toggle'),
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _register = !_register;
                                _error = null;
                              }),
                      child: Text(_register
                          ? 'Have an account? Sign in'
                          : 'New here? Create an account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
