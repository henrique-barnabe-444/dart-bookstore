/// Product page: details, tentative delivery date, related books.
library;

import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'models.dart';
import 'widgets.dart';

class BookDetailPage extends StatelessWidget {
  final int bookId;
  const BookDetailPage({super.key, required this.bookId});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Book')),
      body: AsyncView<BookDetail>(
        load: () => scope.api.book(bookId),
        builder: (context, detail, _) {
          final b = detail.book;
          final text = Theme.of(context).textTheme;
          return ContentWidth(
            child: ListView(children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: BookCover(book: b, height: 220),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.title, style: text.headlineSmall),
                    Text('by ${b.author}', style: text.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      Chip(label: Text(b.category.name)),
                      Chip(label: Text(b.brand.name)),
                    ]),
                    const SizedBox(height: 8),
                    Text(money(b.price), style: text.headlineMedium),
                    const SizedBox(height: 8),
                    Row(children: [
                      const Icon(Icons.local_shipping_outlined),
                      const SizedBox(width: 8),
                      Text('Delivery by ${fmtDate(b.estimatedDelivery)}',
                          key: const ValueKey('delivery-date')),
                    ]),
                    const SizedBox(height: 12),
                    Text(b.description),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      key: const ValueKey('add-to-basket'),
                      icon: const Icon(Icons.add_shopping_cart),
                      label: const Text('Add to basket'),
                      onPressed: () {
                        scope.cart.add(b);
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Added to basket'),
                                duration: Duration(seconds: 2)));
                      },
                    ),
                  ],
                ),
              ),
              BookRow(title: 'Related books', books: detail.related),
              const SizedBox(height: 24),
            ]),
          );
        },
      ),
    );
  }
}
