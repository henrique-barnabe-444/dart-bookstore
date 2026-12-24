/// Payment screen: review and pay. Payment is simulated by the backend.
library;

import 'package:flutter/material.dart';

import 'api.dart';
import 'app_scope.dart';
import 'checkout_page.dart';
import 'confirmation_page.dart';
import 'models.dart';
import 'widgets.dart';

class PaymentPage extends StatefulWidget {
  final CheckoutChoice choice;
  const PaymentPage({super.key, required this.choice});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  bool _busy = false;
  String? _error;

  /// Places the order. On success the basket is emptied (side effect) and the
  /// confirmation replaces this screen so "back" cannot pay twice.
  Future<void> _pay() async {
    final scope = AppScope.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await scope.api.placeOrder(
        lines: scope.cart.lines,
        addressId: widget.choice.address.id!,
        method: widget.choice.method,
        pointsToRedeem: widget.choice.points,
      );
      scope.cart.clear();
      navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => ConfirmationPage(order: order)),
          (r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = AppScope.of(context).cart;
    final c = widget.choice;
    final discount = c.points * pointValue;
    final total = cart.subtotal - discount;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: ContentWidth(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Order summary', style: text.titleLarge),
          for (final l in cart.lines)
            ListTile(
                dense: true,
                title: Text('${l.quantity} × ${l.book.title}'),
                trailing: Text(money(l.total))),
          const Divider(),
          _row('Subtotal', money(cart.subtotal)),
          if (c.points > 0)
            _row('Gift points (${c.points})', '-${money(discount)}'),
          _row('Total', money(total), bold: true, key: 'total'),
          const SizedBox(height: 16),
          Text('Pay with ${c.method.label}', style: text.titleMedium),
          Text('Deliver to ${c.address.label}: ${c.address.summary}'),
          const SizedBox(height: 8),
          const Text(
              'Demo store: payment is simulated and no card details are collected.',
              style: TextStyle(fontStyle: FontStyle.italic)),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                key: const ValueKey('pay-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const ValueKey('pay'),
            onPressed: _busy ? null : _pay,
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text('Pay ${money(total)}'),
          ),
        ]),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false, String? key}) {
    final style = bold ? const TextStyle(fontWeight: FontWeight.bold) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Text(label, style: style),
        const Spacer(),
        Text(value, key: key == null ? null : ValueKey(key), style: style),
      ]),
    );
  }
}
