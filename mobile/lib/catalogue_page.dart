/// Browse tab: search, category and brand filters over a responsive grid.
library;

import 'package:flutter/material.dart';

import 'api.dart';
import 'app_scope.dart';
import 'models.dart';
import 'widgets.dart';

class CataloguePage extends StatefulWidget {
  final int? initialCategory;
  const CataloguePage({super.key, this.initialCategory});

  @override
  State<CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends State<CataloguePage> {
  late int? _category = widget.initialCategory;
  int? _brand;
  String _query = '';
  late Future<List<Book>> _books;
  Future<({List<Named> cats, List<Named> brands})>? _filters;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _filters ??= _loadFilters();
    _books = _fetch();
  }

  Future<({List<Named> cats, List<Named> brands})> _loadFilters() async {
    final api = AppScope.of(context).api;
    return (cats: await api.categories(), brands: await api.brands());
  }

  Future<List<Book>> _fetch() => AppScope.of(context)
      .api
      .books(categoryId: _category, brandId: _brand, query: _query);

  void _refilter(VoidCallback change) => setState(() {
        change();
        _books = _fetch();
      });

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            key: const ValueKey('search'),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search title or author',
                border: OutlineInputBorder()),
            onSubmitted: (v) => _refilter(() => _query = v),
          ),
        ),
        FutureBuilder(
          future: _filters,
          builder: (context, snap) {
            final f = snap.data;
            if (f == null) return const SizedBox(height: 96);
            return Column(children: [
              _chips('Category', f.cats, _category,
                  (id) => _refilter(() => _category = id)),
              _chips('Brand', f.brands, _brand,
                  (id) => _refilter(() => _brand = id)),
            ]);
          },
        ),
        Expanded(
          child: FutureBuilder<List<Book>>(
            future: _books,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(
                    child: Text(friendlyError(snap.error!),
                        textAlign: TextAlign.center));
              }
              final books = snap.data!;
              if (books.isEmpty) {
                return const Center(
                    child: Text('No books match your filters.'));
              }
              return GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisExtent: 270,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: books.length,
                itemBuilder: (_, i) => BookCard(book: books[i]),
              );
            },
          ),
        ),
      ]);

  Widget _chips(String label, List<Named> items, int? selected,
          void Function(int?) onSelect) =>
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            Center(child: Text('$label:')),
            const SizedBox(width: 8),
            for (final c in [null, ...items]) ...[
              Center(
                child: ChoiceChip(
                  key: ValueKey('$label-${c?.id ?? 'all'}'),
                  label: Text(c?.name ?? 'All'),
                  selected: selected == c?.id,
                  onSelected: (_) => onSelect(c?.id),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      );
}
