/// Basket tab: edit quantities, see recommendations, start checkout.
library;

import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'checkout_page.dart';
import 'models.dart';
import 'widgets.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final cart = scope.cart;
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        if (cart.isEmpty) {
          return const Center(child: Text('Your basket is empty.'));
        }
        return Column(children: [
          Expanded(
            child: ListView(children: [
              for (final l in cart.lines)
                ListTile(
                  key: ValueKey('line-${l.book.id}'),
                  leading: const Icon(Icons.menu_book),
                  title: Text(l.book.title),
                  subtitle: Text(
                      '${money(l.book.price)} · delivery by ${fmtDate(l.book.estimatedDelivery)}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        tooltip: 'Remove one',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () =>
                            cart.setQuantity(l.book.id, l.quantity - 1)),
                    Text('${l.quantity}', key: ValueKey('qty-${l.book.id}')),
                    IconButton(
                        tooltip: 'Add one',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () =>
                            cart.setQuantity(l.book.id, l.quantity + 1)),
                  ]),
                ),
              AsyncView<List<Book>>(
                load: scope.api.recommendations,
                builder: (_, recs, __) {
                  final inCart = {for (final l in cart.lines) l.book.id};
                  return BookRow(
                      title: 'You might also like',
                      books:
                          recs.where((b) => !inCart.contains(b.id)).toList());
                },
              ),
            ]),
          ),
          Material(
            elevation: 8,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Text('Subtotal ${money(cart.subtotal)}',
                    key: const ValueKey('subtotal'),
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                FilledButton(
                  key: const ValueKey('checkout'),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CheckoutPage())),
                  child: const Text('Checkout'),
                ),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}
