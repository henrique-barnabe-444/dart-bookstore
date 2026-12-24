/// Checkout: delivery address, gift points and payment option.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'countries.dart';
import 'models.dart';
import 'payment_page.dart';
import 'widgets.dart';

/// Choices made on the checkout screen, handed to the payment screen.
class CheckoutChoice {
  final Address address;
  final PaymentMethod method;
  final int points;
  const CheckoutChoice(this.address, this.method, this.points);
}

class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final api = AppScope.of(context).api;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: AsyncView<({List<Address> addresses, UserProfile me})>(
        load: () async =>
            (addresses: await api.addresses(), me: await api.me()),
        builder: (context, d, _) => ContentWidth(
            child:
                _CheckoutForm(addresses: d.addresses, points: d.me.giftPoints)),
      ),
    );
  }
}

class _CheckoutForm extends StatefulWidget {
  final List<Address> addresses;
  final int points;
  const _CheckoutForm({required this.addresses, required this.points});

  @override
  State<_CheckoutForm> createState() => _CheckoutFormState();
}

class _CheckoutFormState extends State<_CheckoutForm> {
  late List<Address> _addresses = [...widget.addresses];
  Address? _selected;
  PaymentMethod _method = PaymentMethod.card;
  double _points = 0;

  @override
  void initState() {
    super.initState();
    _selected = _addresses.isEmpty ? null : _addresses.first;
  }

  Future<void> _addAddress() async {
    final api = AppScope.of(context).api;
    final draft = await showDialog<Address>(
        context: context, builder: (_) => const _AddressDialog());
    if (draft == null) return;
    try {
      final saved = await api.addAddress(draft);
      setState(() {
        _addresses = [..._addresses, saved];
        _selected = saved;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not save the address.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtotal = AppScope.of(context).cart.subtotal;
    // Same cap as the server: balance and whole subtotal.
    final maxPoints = min(widget.points, (subtotal / pointValue).floor());
    final points = _points.round().clamp(0, maxPoints);
    final text = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Delivery address', style: text.titleLarge),
      for (final a in _addresses)
        RadioListTile<Address>(
          key: ValueKey('address-${a.id}'),
          value: a,
          groupValue: _selected,
          onChanged: (v) => setState(() => _selected = v),
          title: Text(a.label),
          subtitle: Text(a.summary),
        ),
      TextButton.icon(
        key: const ValueKey('add-address'),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add new address'),
        onPressed: _addAddress,
      ),
      const Divider(),
      Text('Gift points', style: text.titleLarge),
      Text('Balance: ${widget.points} points (1 point = ${money(pointValue)})'),
      if (maxPoints > 0)
        Slider(
          key: const ValueKey('points-slider'),
          value: points.toDouble(),
          max: maxPoints.toDouble(),
          divisions: maxPoints,
          label: '$points',
          onChanged: (v) => setState(() => _points = v),
        ),
      Text('Redeeming $points points saves ${money(points * pointValue)}',
          key: const ValueKey('points-summary')),
      const Divider(),
      Text('Payment option', style: text.titleLarge),
      for (final m in PaymentMethod.values)
        RadioListTile<PaymentMethod>(
          key: ValueKey('method-${m.wire}'),
          value: m,
          groupValue: _method,
          onChanged: (v) => setState(() => _method = v!),
          title: Text(m.label),
        ),
      const SizedBox(height: 16),
      FilledButton(
        key: const ValueKey('continue-payment'),
        onPressed: _selected == null
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PaymentPage(
                    choice: CheckoutChoice(_selected!, _method, points)))),
        child: Text(_selected == null
            ? 'Add an address to continue'
            : 'Continue to payment'),
      ),
    ]);
  }
}

class _AddressDialog extends StatefulWidget {
  const _AddressDialog();

  @override
  State<_AddressDialog> createState() => _AddressDialogState();
}

class _AddressDialogState extends State<_AddressDialog> {
  final _form = GlobalKey<FormState>();
  final _v = List.generate(4, (_) => TextEditingController());
  String? _country;
  static const _labels = [
    'Label (e.g. Home)',
    'Street address',
    'City',
    'Postal code',
  ];

  @override
  void dispose() {
    for (final c in _v) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New address'),
        content: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 4; i++)
                TextFormField(
                  key: ValueKey('addr-$i'),
                  controller: _v[i],
                  decoration: InputDecoration(labelText: _labels[i]),
                  validator: (s) =>
                      s == null || s.trim().isEmpty ? 'Required' : null,
                ),
              DropdownButtonFormField<String>(
                key: const ValueKey('addr-country'),
                value: _country,
                isExpanded: true,
                menuMaxHeight: 320,
                hint: const Text('Select a country'),
                decoration: const InputDecoration(
                  labelText: 'Country',
                  helperText: 'Only countries of the American continent',
                ),
                items: [
                  for (final c in americanCountries)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _country = v),
                validator: (v) => v == null ? 'Select a country' : null,
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            key: const ValueKey('save-address'),
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(
                  context,
                  Address(
                    label: _v[0].text.trim(),
                    line1: _v[1].text.trim(),
                    city: _v[2].text.trim(),
                    postalCode: _v[3].text.trim(),
                    country: _country!,
                  ));
            },
            child: const Text('Save'),
          ),
        ],
      );
}
