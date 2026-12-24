/// Dependency access for widgets (no state-management package needed).
library;

import 'package:flutter/material.dart';

import 'api.dart';
import 'cart.dart';

/// Exposes the API, basket and sign-out to the widget tree.
class AppScope extends InheritedWidget {
  final BookstoreApi api;
  final CartModel cart;
  final VoidCallback signOut;
  const AppScope({
    super.key,
    required this.api,
    required this.cart,
    required this.signOut,
    required super.child,
  });

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      api != oldWidget.api || cart != oldWidget.cart;
}
