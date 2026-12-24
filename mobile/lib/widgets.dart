/// Reusable UI pieces shared by several screens.
library;

import 'package:flutter/material.dart';

import 'api.dart';
import 'app_scope.dart';
import 'book_detail_page.dart';
import 'models.dart';

/// Loads data once (and again on retry), showing a spinner, an error with a
/// retry button, or [builder] with the data. Keeps screens free of boilerplate.
class AsyncView<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload)
      builder;
  const AsyncView({super.key, required this.load, required this.builder});

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future = widget.load();

  void _reload() => setState(() {
        _future = widget.load();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(friendlyError(snap.error!), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: _reload, child: const Text('Retry')),
                ]),
              ),
            );
          }
          return widget.builder(context, snap.data as T, _reload);
        },
      );
}

/// Placeholder cover whose colour is derived from the title (stable per book).
class BookCover extends StatelessWidget {
  final Book book;

  /// Fixed height, or null to fill the parent's height.
  final double? height;
  const BookCover({super.key, required this.book, this.height = 120});

  @override
  Widget build(BuildContext context) {
    final hue = (book.title.hashCode.abs() % 360).toDouble();
    final scheme = Theme.of(context).brightness;
    final color =
        HSLColor.fromAHSL(1, hue, 0.45, scheme == Brightness.dark ? 0.30 : 0.75)
            .toColor();
    return Container(
      height: height,
      width: double.infinity,
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      child: Icon(Icons.menu_book, size: (height ?? 120) / 2.5),
    );
  }
}

/// Tappable book tile used in grids and rows; opens the detail page.
class BookCard extends StatelessWidget {
  final Book book;
  const BookCard({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    final cart = AppScope.of(context).cart;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => BookDetailPage(bookId: book.id))),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: BookCover(book: book, height: null)),
              const SizedBox(height: 8),
              Text(book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall),
              Text(book.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall),
              Row(children: [
                Flexible(
                  child: Text(money(book.price),
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                const Spacer(),
                IconButton(
                  key: ValueKey('add-${book.id}'),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Add to basket',
                  icon: const Icon(Icons.add_shopping_cart),
                  onPressed: () {
                    cart.add(book);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                          content: Text('Added "${book.title}" to basket'),
                          duration: const Duration(seconds: 2)));
                  },
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Titled horizontal strip of [BookCard]s; renders nothing when empty.
class BookRow extends StatelessWidget {
  final String title;
  final List<Book> books;
  const BookRow({super.key, required this.title, required this.books});

  @override
  Widget build(BuildContext context) {
    if (books.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        SizedBox(
          height: 250,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: books.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) =>
                SizedBox(width: 150, child: BookCard(book: books[i])),
          ),
        ),
      ],
    );
  }
}

/// Centres page content with a readable max width on tablets / wide screens.
class ContentWidth extends StatelessWidget {
  final Widget child;
  const ContentWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720), child: child),
      );
}
