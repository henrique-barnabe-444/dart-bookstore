/// Basket state shared by the whole app.
library;

import 'package:flutter/foundation.dart';

import 'models.dart';

/// In-memory basket. Prices shown here are indicative only: the server
/// recomputes every total from its own catalogue when the order is placed.
class CartModel extends ChangeNotifier {
  final Map<int, CartLine> _lines = {};

  List<CartLine> get lines => _lines.values.toList();
  bool get isEmpty => _lines.isEmpty;
  int get count => _lines.values.fold(0, (n, l) => n + l.quantity);
  double get subtotal => _lines.values.fold(0.0, (s, l) => s + l.total);

  /// Adds one copy (capped at 20, the server limit per line).
  void add(Book book) {
    final line = _lines[book.id];
    if (line == null) {
      _lines[book.id] = CartLine(book, 1);
    } else if (line.quantity < 20) {
      line.quantity++;
    }
    notifyListeners();
  }

  /// Sets a quantity; zero or less removes the line.
  void setQuantity(int bookId, int quantity) {
    if (quantity <= 0) {
      _lines.remove(bookId);
    } else {
      _lines[bookId]?.quantity = quantity.clamp(1, 20);
    }
    notifyListeners();
  }

  void clear() {
    _lines.clear();
    notifyListeners();
  }
}
