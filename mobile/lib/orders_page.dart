/// Orders tab: history, "buy it again" and 48-hour cancellation.
library;

import 'package:flutter/material.dart';

import 'api.dart';
import 'app_scope.dart';
import 'models.dart';
import 'widgets.dart';

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) => AsyncView<List<Order>>(
        load: AppScope.of(context).api.orders,
        builder: (context, orders, reload) {
          if (orders.isEmpty) {
            return const Center(child: Text('No orders yet.'));
          }
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(children: [
              for (final o in orders) _OrderTile(order: o, onChanged: reload),
            ]),
          );
        },
      );
}

class _OrderTile extends StatelessWidget {
  final Order order;
  final VoidCallback onChanged;
  const _OrderTile({required this.order, required this.onChanged});

  Future<void> _cancel(BuildContext context) async {
    final api = AppScope.of(context).api;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Cancel order #${order.id}?'),
        content: const Text('Redeemed gift points are refunded.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep order')),
          FilledButton(
              key: const ValueKey('confirm-cancel'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cancel order')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.cancelOrder(order.id);
      messenger.showSnackBar(const SnackBar(content: Text('Order cancelled.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final cart = AppScope.of(context).cart;
    return ExpansionTile(
      key: ValueKey('order-${order.id}'),
      title: Text('Order #${order.id} · ${money(order.total)}'),
      subtitle: Text(
          '${fmtDate(order.createdAt)} · ${order.cancelled ? 'Cancelled' : 'Placed'}'),
      childrenPadding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        for (final i in order.items)
          ListTile(
              dense: true,
              title: Text(i.book.title),
              trailing: Text('${i.quantity} × ${money(i.unitPrice)}')),
        Row(children: [
          TextButton.icon(
            key: ValueKey('buy-again-${order.id}'),
            icon: const Icon(Icons.replay),
            label: const Text('Buy it again'),
            onPressed: () {
              for (final i in order.items) {
                for (var n = 0; n < i.quantity; n++) {
                  cart.add(i.book);
                }
              }
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Added to basket'),
                  duration: Duration(seconds: 2)));
            },
          ),
          if (order.canCancel)
            TextButton.icon(
              key: ValueKey('cancel-${order.id}'),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancel order'),
              onPressed: () => _cancel(context),
            ),
        ]),
      ],
    );
  }
}
