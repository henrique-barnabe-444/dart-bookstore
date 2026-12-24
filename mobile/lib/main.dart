import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'api.dart';
import 'app_scope.dart';
import 'cart.dart';
import 'home_page.dart';
import 'login_page.dart';
import 'session.dart';

void main() {
  runApp(BookstoreApp(
      api: HttpBookstoreApi(http.Client()), store: SecureTokenStore()));
}

/// Root widget. Light/dark follow the system setting; both share one seed colour.
class BookstoreApp extends StatefulWidget {
  final BookstoreApi api;
  final TokenStore store;
  const BookstoreApp({super.key, required this.api, required this.store});

  @override
  State<BookstoreApp> createState() => _BookstoreAppState();
}

class _BookstoreAppState extends State<BookstoreApp> {
  static const _seed = Colors.indigo;
  final _cart = CartModel();
  bool _restoring = true;
  bool _signedIn = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    widget.api.onUnauthorized =
        () => _signOut(notice: 'Session expired. Please sign in again.');
    _restore();
  }

  /// Reuses a stored token only if the server still accepts it.
  Future<void> _restore() async {
    final token = await widget.store.read();
    if (token != null) {
      widget.api.token = token;
      try {
        await widget.api.me();
        _signedIn = true;
      } catch (_) {
        widget.api.token = null;
        await widget.store.clear();
      }
    }
    if (mounted) setState(() => _restoring = false);
  }

  Future<AuthFailure?> _auth({
    required bool register,
    required String username,
    required String name,
    required String password,
  }) async {
    final r = register
        ? await widget.api.register(username, name, password)
        : await widget.api.signIn(username, password);
    if (r.token == null) return r.failure;
    widget.api.token = r.token;
    await widget.store.write(r.token!);
    setState(() {
      _signedIn = true;
      _notice = null;
    });
    return null;
  }

  Future<void> _signOut({String? notice}) async {
    if (!_signedIn) return;
    widget.api.token = null;
    _cart.clear();
    await widget.store.clear();
    if (mounted) {
      setState(() {
        _signedIn = false;
        _notice = notice;
      });
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Bookstore',
        theme: ThemeData(colorSchemeSeed: _seed, useMaterial3: true),
        darkTheme: ThemeData(
            colorSchemeSeed: _seed,
            brightness: Brightness.dark,
            useMaterial3: true),
        // The scope sits above the Navigator so pushed routes can reach it too.
        builder: (context, child) => AppScope(
          api: widget.api,
          cart: _cart,
          signOut: _signOut,
          child: child!,
        ),
        home: _restoring
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : _signedIn
                ? const HomePage()
                : LoginPage(onSubmit: _auth, notice: _notice),
      );
}
