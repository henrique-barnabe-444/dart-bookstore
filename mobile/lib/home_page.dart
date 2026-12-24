/// Signed-in shell: bottom navigation over Home, Browse, Basket and Orders.
library;

import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'cart_page.dart';
import 'catalogue_page.dart';
import 'models.dart';
import 'orders_page.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tab = 0;
  int? _category;

  void _browse(int? categoryId) => setState(() {
        _category = categoryId;
        _tab = 1;
      });

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final tabs = <Widget>[
      _HomeTab(onBrowse: _browse),
      CataloguePage(key: ValueKey(_category), initialCategory: _category),
      const CartPage(),
      const OrdersPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookstore'),
        actions: [
          IconButton(
              key: const ValueKey('sign-out'),
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: scope.signOut),
        ],
      ),
      body: ContentWidthIfNarrowTab(tab: _tab, child: tabs[_tab]),
      bottomNavigationBar: ListenableBuilder(
        listenable: scope.cart,
        builder: (context, _) => NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() {
            if (i == 1) _category = null;
            _tab = i;
          }),
          destinations: [
            const NavigationDestination(
                icon: Icon(Icons.home_outlined), label: 'Home'),
            const NavigationDestination(
                icon: Icon(Icons.search), label: 'Browse'),
            NavigationDestination(
                icon: Badge(
                    isLabelVisible: scope.cart.count > 0,
                    label: Text('${scope.cart.count}'),
                    child: const Icon(Icons.shopping_basket_outlined)),
                label: 'Basket'),
            const NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined), label: 'Orders'),
          ],
        ),
      ),
    );
  }
}

/// Wraps tab content in [ContentWidth] (the catalogue grid manages its own width).
class ContentWidthIfNarrowTab extends StatelessWidget {
  final int tab;
  final Widget child;
  const ContentWidthIfNarrowTab(
      {super.key, required this.tab, required this.child});

  @override
  Widget build(BuildContext context) =>
      tab == 1 ? child : ContentWidth(child: child);
}

/// Landing tab: recommendations, "buy it again" from order history, categories.
class _HomeTab extends StatelessWidget {
  final void Function(int? categoryId) onBrowse;
  const _HomeTab({required this.onBrowse});

  @override
  Widget build(BuildContext context) {
    final api = AppScope.of(context).api;
    return AsyncView<({List<Book> recs, List<Order> orders, List<Named> cats})>(
      load: () async {
        final r = await Future.wait([
          api.recommendations(),
          api.orders(),
          api.categories(),
        ]);
        return (
          recs: r[0] as List<Book>,
          orders: r[1] as List<Order>,
          cats: r[2] as List<Named>
        );
      },
      builder: (context, d, reload) {
        // Distinct books from active past orders, most recent first.
        final seen = <int>{};
        final again = [
          for (final o in d.orders.where((o) => !o.cancelled))
            for (final i in o.items)
              if (seen.add(i.book.id)) i.book
        ];
        return RefreshIndicator(
          onRefresh: () async => reload(),
          child: ListView(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text('Shop by category',
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in d.cats)
                  ActionChip(
                      key: ValueKey('cat-${c.id}'),
                      label: Text(c.name),
                      onPressed: () => onBrowse(c.id)),
              ]),
            ),
            BookRow(title: 'Buy it again', books: again),
            BookRow(
                title: again.isEmpty ? 'Popular books' : 'Recommended for you',
                books: d.recs),
          ]),
        );
      },
    );
  }
}
