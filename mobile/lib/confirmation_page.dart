/// Purchase confirmation shown after a successful order.
library;

import 'package:flutter/material.dart';

import 'models.dart';
import 'widgets.dart';

class ConfirmationPage extends StatelessWidget {
  final Order order;
  const ConfirmationPage({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final latest = order.items
        .map((i) => i.book.estimatedDelivery)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    return Scaffold(
      appBar: AppBar(
          title: const Text('Order confirmed'),
          automaticallyImplyLeading: false),
      body: ContentWidth(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Icon(Icons.check_circle,
              size: 96, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          Text('Thank you! Your purchase is complete.',
              key: const ValueKey('confirmation'),
              textAlign: TextAlign.center,
              style: text.headlineSmall),
          const SizedBox(height: 16),
          Text('Order #${order.id} · ${money(order.total)}',
              textAlign: TextAlign.center, style: text.titleMedium),
          Text('Payment reference ${order.paymentRef}',
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
              'Estimated delivery by ${fmtDate(latest)} to ${order.address.summary}',
              textAlign: TextAlign.center),
          Text('You earned ${order.pointsEarned} gift points.',
              textAlign: TextAlign.center),
          Text(
              'You can cancel this order until ${fmtDate(order.cancellableUntil)} (48 hours).',
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(
            key: const ValueKey('continue-shopping'),
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            child: const Text('Continue shopping'),
          ),
        ]),
      ),
    );
  }
}
